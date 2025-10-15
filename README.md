
# KIU DevOps Challenge — Terraform + Kubernetes (EKS) + RDS (PostgreSQL)

Este proyecto despliega una infraestructura mínima pero realista en AWS para correr una app en Kubernetes (EKS) con una base RDS PostgreSQL.
Incluye manifiestos de Kubernetes para una app de ejemplo de estilo contador de accesos a al web expuesta públicamente mediante LoadBalancer


## Arquitectura (resumen)
- **VPC** con subnets públicas y privadas. Los workers estan en una red privada con Nat Gateway
- **EKS** (cluster + node group) en subnets privadas 
- **RDS PostgreSQL** en subnets privadas, accesible solo desde los nodos del EKS.
- **Service (LoadBalancer)** para exponer la app de ejemplo públicamente.

## Requisitos previos
- macOS con [Homebrew](https://brew.sh/)
- AWS CLI, Terraform, kubectl, Helm
- Usuario/credenciales en AWS con permisos suficientes en mi cuenta personal de aws

## Instalación de herramientas (macOS)
```bash
# Homebrew (si no lo tenés)
/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"

# Herramientas
brew update
brew install awscli terraform kubectl helm
aws --version; terraform -version; kubectl version --client; helm version
```

## Configurar AWS y presupuesto
```bash
aws configure  # ingresa Access Key, Secret, region (ej. us-east-1) y output json
```

## Despliegue
```bash
cd terraform
terraform init
terraform plan -var="region=us-east-1"
terraform apply -auto-approve -var="region=us-east-1"
```

Configura kubectl contra EKS:
```bash
aws eks update-kubeconfig --region us-east-1 --name kiu-eks
```

Despliega la app:
```bash
cd ../k8s-app
kubectl apply -f deployment.yaml
kubectl apply -f service.yaml
# (opcional) kubectl get svc -w
```


## Variables útiles
En `terraform/variables.tf` encontrarás opciones como:
- `region` (por defecto `us-east-1`)
- `create_rds` (true/false)
- `db_instance_class` (por defecto `db.t3.micro`)
- `min_size`, `max_size` del node group EKS


#Estado de la app
emmanuelsanabria@MacBook-Air-de-Emmanuel terraform % kubectl rollout status deploy/kiu-app
deployment "kiu-app" successfully rolled out
emmanuelsanabria@MacBook-Air-de-Emmanuel terraform % kubectl get deploy kiu-app -o wide
NAME      READY   UP-TO-DATE   AVAILABLE   AGE     CONTAINERS   IMAGES                                                       SELECTOR
kiu-app   2/2     2            2           3h25m   kiu-app      410090514798.dkr.ecr.us-east-1.amazonaws.com/kiu-db-app:v1   app=kiu-app
emmanuelsanabria@MacBook-Air-de-Emmanuel terraform % kubectl get pods -l app=kiu-app -o wide
NAME                       READY   STATUS    RESTARTS   AGE    IP            NODE                          NOMINATED NODE   READINESS GATES
kiu-app-8498df44cd-lkwvz   1/1     Running   0          170m   10.0.12.225   ip-10-0-12-126.ec2.internal   <none>           <none>
kiu-app-8498df44cd-sxx9r   1/1     Running   0          170m   10.0.11.223   ip-10-0-11-213.ec2.internal   <none>           <none>
emmanuelsanabria@MacBook-Air-de-Emmanuel terraform % kubectl get svc kiu-app-lb -o wide
NAME         TYPE           CLUSTER-IP     EXTERNAL-IP                                                               PORT(S)        AGE     SELECTOR
kiu-app-lb   LoadBalancer   172.20.96.46   a866640356cff43eabd99b5b999ea967-2072839168.us-east-1.elb.amazonaws.com   80:31032/TCP   3h25m   app=kiu-app
emmanuelsanabria@MacBook-Air-de-Emmanuel terraform % LB=$(kubectl get svc kiu-app-lb -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'); echo "LB DNS: http://$LB/"
LB DNS: http://a866640356cff43eabd99b5b999ea967-2072839168.us-east-1.elb.amazonaws.com/


#Health y endpoint principal
emmanuelsanabria@MacBook-Air-de-Emmanuel terraform % curl -s "http://$LB/health"

ok%
emmanuelsanabria@MacBook-Air-de-Emmanuel terraform % curl -s "http://$LB/"

{"ok":true,"message":"Hello from KIU app 👋","total_visits":40,"db_host":"kiu-postgres.cqrisu6eg4um.us-east-1.rds.amazonaws.com"}%


# HPA y metricas
emmanuelsanabria@MacBook-Air-de-Emmanuel terraform % kubectl describe hpa kiu-app

Name:                                                  kiu-app
Namespace:                                             default
Labels:                                                <none>
Annotations:                                           <none>
CreationTimestamp:                                     Tue, 14 Oct 2025 14:14:52 -0300
Reference:                                             Deployment/kiu-app
Metrics:                                               ( current / target )
  resource cpu on pods  (as a percentage of request):  1% (1m) / 70%
Min replicas:                                          2
Max replicas:                                          5
Deployment pods:                                       2 current / 2 desired
Conditions:
  Type            Status  Reason            Message
  ----            ------  ------            -------
  AbleToScale     True    ReadyForNewScale  recommended size matches current size
  ScalingActive   True    ValidMetricFound  the HPA was able to successfully calculate a replica count from cpu resource utilization (percentage of request)
  ScalingLimited  True    TooFewReplicas    the desired replica count is less than the minimum replica count
Events:           <none>
emmanuelsanabria@MacBook-Air-de-Emmanuel terraform % kubectl top pods

NAME                       CPU(cores)   MEMORY(bytes)
kiu-app-8498df44cd-lkwvz   2m           34Mi
kiu-app-8498df44cd-sxx9r   1m           32Mi
emmanuelsanabria@MacBook-Air-de-Emmanuel terraform %


# Configuracion TLS hacia la base de datos
emmanuelsanabria@MacBook-Air-de-Emmanuel terraform % POD=$(kubectl get pods -l app=kiu-app -o jsonpath='{.items[0].metadata.name}')

emmanuelsanabria@MacBook-Air-de-Emmanuel terraform % kubectl exec -it "$POD" -- printenv | grep -E '^DB_(HOST|USER|NAME|SSL)'

DB_NAME=appdb
DB_SSL=true
DB_HOST=kiu-postgres.cqrisu6eg4um.us-east-1.rds.amazonaws.com
DB_USER=appuser
emmanuelsanabria@MacBook-Air-de-Emmanuel terraform %

s




## Notas de seguridad (laboratorio)
- Subnets privadass para nodos EKS + NAT.
- Secrets en Kubernetes para credenciales.
- SG de RDS solo permite tráfico desde los SG de nodos EKS.
- Transporte cifrado app --> BD: DB_SSL=true (TLS en la conexión).
- Límites de contenedor: requests/limits en el Deployment (base para HPA y aislamiento).
- HPA: autoescalado de pods por CPU.
- Storage autoscaling en RDS: evita quedarte sin disco.


## Mejoras
- Para conexiones simultaneas agregar un pool RDS Proxy o migraria tambien a AWS Aurora database para mejorar performance
- Para HA de la base de datos agregaria una o mas Read replicas si los accesos de los usuarios son para leer datos.
- Para mejorar la performance podria cambiar la talla tando del RDS como de los worker 
- Podria usar cloudfront si tengo contenido estatico y mejorar el acceso de muchos usuarios
- Namespace dedicado
- NetworkPolicy para aislamiento
- Usar roles para los accesos entre los servicios. Por cuestion de tiempo solo use mi cuenta personal a fin del challenge pero se deberia usar roles para los accesos

#Conclusion
La infraestructura expone solo el servicio necesario al público, mantiene los workers y la base de datos en redes privadas, cifra el tránsito hacia la DB con TLS, restringe el acceso mediante Security Groups, gestiona secretos fuera del código, aplica límites de recursos y autoescalado, y habilita escaneo de imágenes y logging del control plane. Con RDS Proxy y storage autoscaling, la solución está preparada para alta concurrencia y crecimiento controlado.
