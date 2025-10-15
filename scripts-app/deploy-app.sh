#!/usr/bin/env bash
set -euo pipefail

REGION="${1:-us-east-1}"
APP_NAME="kiu-db-app"
AWS_ACCOUNT_ID=$(aws sts get-caller-identity --query Account --output text)

cd "$(dirname "$0")"/..

echo "Obteniendo endpoint de RDS desde Terraform..."
RDS_HOST=$(terraform -chdir=../terraform output -raw rds_endpoint || true)
if [[ -z "${RDS_HOST}" || "${RDS_HOST}" == "null" ]]; then
  echo "No hay RDS endpoint. Asegurate de crearla con create_rds=true en Terraform."
  exit 1
fi

DB_USER="appuser"
DB_PASS="ChangeMe123!"
DB_NAME="appdb"

echo "Creando/actualizando Secret db-secret..."
kubectl delete secret db-secret --ignore-not-found
kubectl create secret generic db-secret \
  --from-literal=DB_HOST="${RDS_HOST}" \
  --from-literal=DB_USER="${DB_USER}" \
  --from-literal=DB_PASS="${DB_PASS}" \
  --from-literal=DB_NAME="${DB_NAME}"

echo "Preparando ECR..."
aws ecr describe-repositories --repository-names "${APP_NAME}" --region "${REGION}" >/dev/null 2>&1 || \
  aws ecr create-repository --repository-name "${APP_NAME}" --region "${REGION}" >/dev/null

aws ecr get-login-password --region "${REGION}" | \
  docker login --username AWS --password-stdin "${AWS_ACCOUNT_ID}.dkr.ecr.${REGION}.amazonaws.com"

IMAGE_URI="${AWS_ACCOUNT_ID}.dkr.ecr.${REGION}.amazonaws.com/${APP_NAME}:v1"

echo "Construyendo y subiendo imagen ${IMAGE_URI} ..."
docker build -t "${APP_NAME}:v1" ./app
docker tag "${APP_NAME}:v1" "${IMAGE_URI}"
docker push "${IMAGE_URI}"

echo "Aplicando manifests con la imagen correcta..."
sed "s|IMAGE_URI_PLACEHOLDER|${IMAGE_URI}|g" ./k8s-app/deployment.yaml | kubectl apply -f -

echo "Listo. DNS del LB:"
echo "kubectl get svc kiu-app-lb -o jsonpath='{.status.loadBalancer.ingress[0].hostname}'; echo"
