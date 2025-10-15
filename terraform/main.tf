
module "vpc" {
  source = "./modules/vpc"

  name = "kiu-vpc"
  cidr = "10.0.0.0/16"

  azs             = ["${var.region}a", "${var.region}b"]
  public_subnets  = ["10.0.1.0/24", "10.0.2.0/24"]
  private_subnets = ["10.0.11.0/24", "10.0.12.0/24"]

  enable_nat_gateway   = true
  single_nat_gateway   = true
  enable_dns_hostnames = true
  enable_dns_support   = true
  enable_k8s_tags      = true
  cluster_name         = "kiu-eks"
}

module "eks" {
  source = "./modules/eks"

  cluster_name = var.cluster_name
  vpc_id       = module.vpc.vpc_id
  subnet_ids   = module.vpc.private_subnets

  min_size     = var.min_size
  desired_size = var.desired_size
  max_size     = var.max_size
}

resource "aws_security_group" "rds_sg" {
  name        = "kiu-rds-sg"
  description = "Allow postgres from EKS nodes"
  vpc_id      = module.vpc.vpc_id

  ingress {
    description = "Postgres from EKS node SGs"
    from_port   = 5432
    to_port     = 5432
    protocol    = "tcp"
    security_groups = compact([
      module.eks.node_security_group_id,
      var.workers_sg_id # ej: "sg-0ab2ea4fd6c1f4ce2"
    ])
  }

  egress {
    from_port   = 0
    to_port     = 0
    protocol    = "-1"
    cidr_blocks = ["0.0.0.0/0"]
  }

  tags = { Name = "kiu-rds-sg" }
}

resource "aws_db_subnet_group" "rds_subnets" {
  name       = "kiu-rds-subnet-group"
  subnet_ids = module.vpc.private_subnets
}

resource "aws_db_instance" "postgres" {
  count                 = var.create_rds ? 1 : 0
  identifier            = "kiu-postgres"
  engine                = "postgres"
  engine_version        = "15.7"
  instance_class        = var.db_instance_class
  username              = var.db_username
  password              = var.db_password
  db_name               = var.db_name
  allocated_storage     = 20
  max_allocated_storage = 100
  storage_encrypted     = true
  multi_az              = true
  publicly_accessible   = false
  skip_final_snapshot   = true

  vpc_security_group_ids = [aws_security_group.rds_sg.id]
  db_subnet_group_name   = aws_db_subnet_group.rds_subnets.name

  deletion_protection     = false
  backup_retention_period = 1
  apply_immediately       = true
  monitoring_interval     = 0

  tags = { Name = "kiu-postgres" }
}
