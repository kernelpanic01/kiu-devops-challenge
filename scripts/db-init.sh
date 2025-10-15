#!/usr/bin/env bash
set -euo pipefail

ENDPOINT=$(terraform -chdir=../terraform output -raw rds_endpoint 2>/dev/null || true)
REGION=$(terraform -chdir=../terraform output -raw region)
CLUSTER=$(terraform -chdir=../terraform output -raw cluster_name)

if [[ -z "${ENDPOINT}" || "${ENDPOINT}" == "null" ]]; then
  echo "RDS no está creado o no hay endpoint disponible. Verifica create_rds=true y terraform apply."
  exit 1
fi

echo "Endpoint RDS: ${ENDPOINT}"
echo "Creando Pod temporal con psql para probar conexión..."

cat <<'YAML' | kubectl apply -f -
apiVersion: v1
kind: Pod
metadata:
  name: psql-client
spec:
  containers:
    - name: psql
      image: bitnami/postgresql:15
      command: ["sleep","3600"]
  restartPolicy: Never
YAML

echo "Esperando a que el Pod esté listo..."
kubectl wait --for=condition=Ready pod/psql-client --timeout=120s

echo "Intentando conectarse a PostgreSQL (usuario: appuser, db: appdb)"
kubectl exec -it psql-client -- bash -lc "PGPASSWORD=ChangeMe123! psql -h ${ENDPOINT} -U appuser -d appdb -c 'CREATE TABLE IF NOT EXISTS ping(id SERIAL PRIMARY KEY, ts TIMESTAMP DEFAULT now()); INSERT INTO ping DEFAULT VALUES; SELECT * FROM ping LIMIT 5;'"

echo "Listo. Para limpiar: kubectl delete pod psql-client
