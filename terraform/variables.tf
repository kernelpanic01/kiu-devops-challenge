
variable "region" {
  description = "AWS region"
  type        = string
  default     = "us-east-1"
}

variable "cluster_name" {
  description = "EKS cluster name"
  type        = string
  default     = "kiu-eks"
}

variable "create_rds" {
  description = "Whether to create RDS PostgreSQL"
  type        = bool
  default     = true
}

variable "db_name" {
  description = "Database name"
  type        = string
  default     = "appdb"
}

variable "db_username" {
  description = "Database master username"
  type        = string
  sensitive   = true
}

variable "db_password" {
  description = "Database master password"
  type        = string
  sensitive   = true
}

variable "db_instance_class" {
  description = "RDS instance class"
  type        = string
  default     = "db.t3.micro"
}

variable "min_size" {
  description = "EKS node group min size"
  type        = number
  default     = 1
}

variable "desired_size" {
  description = "EKS node group desired size"
  type        = number
  default     = 2
}

variable "max_size" {
  description = "EKS node group max size"
  type        = number
  default     = 5
}

variable "workers_sg_id" {
  description = "Security Group ID de los workers que deben conectarse al RDS"
  type        = string
  default     = "sg-0ab2ea4fd6c1f4ce2"
}

