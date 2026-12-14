#!/usr/bin/env bash
# Complementos del clúster que necesita el entorno PROD del chart:
#   - ingress-nginx : controlador de Ingress (sin él el Ingress no obtiene ADDRESS
#                     y ArgoCD deja la app en "Progressing")
#   - metrics-server: métricas de CPU/memoria para el HorizontalPodAutoscaler
set -euo pipefail

echo ">> Instalando ingress-nginx (manifiesto oficial para kind)"
# El controlador de kind solo se programa en nodos con esta etiqueta
kubectl label nodes --all ingress-ready=true --overwrite
kubectl apply -f https://raw.githubusercontent.com/kubernetes/ingress-nginx/main/deploy/static/provider/kind/deploy.yaml
kubectl -n ingress-nginx rollout status deploy/ingress-nginx-controller --timeout=300s

echo ">> Instalando metrics-server"
kubectl apply -f https://github.com/kubernetes-sigs/metrics-server/releases/latest/download/components.yaml
# En kind los kubelets usan certificados autofirmados
kubectl -n kube-system patch deploy metrics-server --type=json \
  -p='[{"op":"add","path":"/spec/template/spec/containers/0/args/-","value":"--kubelet-insecure-tls"}]' || true
kubectl -n kube-system rollout status deploy/metrics-server --timeout=180s

echo ">> Listo"
kubectl get ingressclass
