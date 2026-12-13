#!/usr/bin/env bash
# Prueba el microservicio desplegado en un namespace (por defecto catalogo-dev).
set -euo pipefail
NS="${1:-catalogo-dev}"

kubectl -n "$NS" get deploy,pods,svc,cm
kubectl -n "$NS" port-forward svc/catalogo-api 8080:80 >/dev/null 2>&1 &
PF=$!
trap 'kill $PF' EXIT
sleep 3

echo; echo "GET /info";            curl -s localhost:8080/info; echo
echo; echo "POST /api/v1/productos"
curl -s -X POST localhost:8080/api/v1/productos -H 'Content-Type: application/json' \
     -d '{"nombre":"Monitor","precio":899.9,"stock":5}'; echo
echo; echo "GET /api/v1/productos"; curl -s localhost:8080/api/v1/productos; echo
