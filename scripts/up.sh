#!/usr/bin/env bash
set -e
cd "$(dirname "$0")/.."

echo ">> Refreshing Helm repos"
helm repo update

echo ">> Creating cluster + ArgoCD"
(cd infra/local && terraform init -input=false && terraform apply -auto-approve)
kubectl config use-context kind-platform-demo

echo ">> Building and loading app image"

if [ -n "$DD_API_KEY" ]; then
  echo ">> Creating Datadog secret"
  kubectl create namespace observability --dry-run=client -o yaml | kubectl apply -f -
  kubectl -n observability create secret generic datadog \
    --from-literal=api-key="$DD_API_KEY" --dry-run=client -o yaml | kubectl apply -f -
fi

echo ">> Handing over to ArgoCD"
kubectl apply -f gitops/root-app.yaml

echo "Done. Wait 5-10 min, then: kubectl get applications -n argocd"