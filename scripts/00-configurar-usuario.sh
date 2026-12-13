#!/usr/bin/env bash
# Reemplaza el marcador "usuario-github" por su usuario real de GitHub en todos
# los manifiestos (values de Helm, Applications de ArgoCD, etc.).
# Uso: ./scripts/00-configurar-usuario.sh mi-usuario [nombre-repo]
set -euo pipefail

USUARIO="${1:?Uso: $0 <usuario-github> [nombre-repo]}"
REPO="${2:-k8s-catalogo}"
USUARIO_LC="$(echo "$USUARIO" | tr '[:upper:]' '[:lower:]')"   # GHCR exige minúsculas
cd "$(dirname "$0")/.."

for f in helm/catalogo-api/values*.yaml argocd/*.yaml; do
  # URL del repo Git y repositorio de imagen
  sed -i.bak \
    -e "s#github.com/usuario-github/k8s-catalogo.git#github.com/${USUARIO}/${REPO}.git#g" \
    -e "s#ghcr.io/usuario-github/#ghcr.io/${USUARIO_LC}/#g" \
    -e "s#username: usuario-github#username: ${USUARIO}#g" \
    "$f"
  rm -f "$f.bak"
done
echo "Listo: manifiestos apuntan a github.com/${USUARIO}/${REPO} y ghcr.io/${USUARIO_LC}/catalogo-api"
