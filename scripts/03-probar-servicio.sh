#!/usr/bin/env bash
# Prueba el microservicio desplegado en un namespace (por defecto catalogo-dev).
# Uso: ./scripts/03-probar-servicio.sh [catalogo-dev|catalogo-prod]
set -euo pipefail
NS="${1:-catalogo-dev}"
PUERTO_LOCAL=8080

kubectl -n "$NS" get deploy,pods,svc,cm

# Si el namespace aún no tiene el servicio (p. ej. prod sin sincronizar), avisar
if ! kubectl -n "$NS" get svc catalogo-api >/dev/null 2>&1; then
  echo
  echo "No existe el servicio catalogo-api en '$NS'."
  echo "Si es prod, pulse SYNC en la aplicación catalogo-api-prod de ArgoCD."
  exit 1
fi

# Esperar a que el Deployment esté disponible antes de probar
echo; echo ">> Esperando a que el despliegue esté listo..."
if ! kubectl -n "$NS" rollout status deploy/catalogo-api --timeout=120s; then
  echo
  echo "El despliegue no está listo. Eventos recientes del pod:"
  kubectl -n "$NS" get events --sort-by=.lastTimestamp | tail -5
  exit 1
fi

# Exponer el servicio en localhost mientras dura la prueba
kubectl -n "$NS" port-forward svc/catalogo-api ${PUERTO_LOCAL}:80 >/dev/null 2>&1 &
PF=$!
trap 'kill $PF 2>/dev/null || true' EXIT
sleep 3

echo; echo "GET /info";            curl -s localhost:${PUERTO_LOCAL}/info; echo
echo; echo "POST /api/v1/productos"
curl -s -X POST localhost:${PUERTO_LOCAL}/api/v1/productos -H 'Content-Type: application/json' \
     -d '{"nombre":"Monitor","precio":899.9,"stock":5}'; echo
echo; echo "GET /api/v1/productos"; curl -s localhost:${PUERTO_LOCAL}/api/v1/productos; echo
