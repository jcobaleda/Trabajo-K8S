#!/usr/bin/env bash
# Crea un clúster local de Kubernetes con kind (Kubernetes IN Docker).
# Requisitos: Docker y kind (brew install kind).
# Alternativas equivalentes: minikube, k3d o el Kubernetes de Docker Desktop.
set -euo pipefail

CLUSTER="${1:-catalogo}"

if kind get clusters 2>/dev/null | grep -qx "$CLUSTER"; then
  echo "El clúster '$CLUSTER' ya existe"
else
  kind create cluster --name "$CLUSTER" --wait 120s
fi
kubectl cluster-info --context "kind-$CLUSTER"
kubectl get nodes
