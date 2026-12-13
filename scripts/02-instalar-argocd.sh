#!/usr/bin/env bash
# Instala ArgoCD en el clúster y registra el proyecto y las aplicaciones.
set -euo pipefail
cd "$(dirname "$0")/.."

echo ">> Instalando ArgoCD (manifiestos oficiales, versión estable)"
kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f -
kubectl apply -n argocd --server-side --force-conflicts \
  -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

echo ">> Esperando a que los componentes de ArgoCD estén listos"
kubectl -n argocd rollout status deploy/argocd-server --timeout=300s
kubectl -n argocd rollout status deploy/argocd-repo-server --timeout=300s
kubectl -n argocd rollout status statefulset/argocd-application-controller --timeout=300s

# Si el repo es privado, registre primero argocd/repo-secret.yaml (ver ejemplo)
if [ -f argocd/repo-secret.yaml ]; then
  kubectl apply -f argocd/repo-secret.yaml
fi

echo ">> Registrando AppProject y Applications (Git como fuente de verdad)"
kubectl apply -f argocd/project.yaml
kubectl apply -f argocd/application-dev.yaml
kubectl apply -f argocd/application-prod.yaml

echo
echo "Contraseña inicial del usuario 'admin':"
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath='{.data.password}' | base64 -d; echo
echo
echo "Abra la UI con:  kubectl -n argocd port-forward svc/argocd-server 8443:443"
echo "y navegue a     https://localhost:8443"
