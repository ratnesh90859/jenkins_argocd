#!/bin/bash
# ============================================================
# scripts/02_argocd_setup.sh
# Run AFTER 01_gcp_setup.sh.
# Installs ArgoCD on your GKE cluster and prints the admin password.
# ============================================================

set -e

echo "========================================"
echo " ArgoCD Installation Script"
echo "========================================"

# 1. Create argocd namespace
echo ""
echo "[1/4] Creating argocd namespace..."
kubectl create namespace argocd 2>/dev/null || echo "  Namespace already exists."

# 2. Install ArgoCD
echo ""
echo "[2/4] Installing ArgoCD (this takes ~2 minutes)..."
kubectl apply -n argocd \
    -f https://raw.githubusercontent.com/argoproj/argo-cd/stable/manifests/install.yaml

# 3. Wait for pods to be ready
echo ""
echo "[3/4] Waiting for ArgoCD pods to be ready..."
kubectl wait --for=condition=available deployment/argocd-server \
    -n argocd --timeout=120s

# 4. Get admin password and print instructions
echo ""
echo "[4/4] Retrieving admin password..."
ARGOCD_PASSWORD=$(kubectl get secret argocd-initial-admin-secret \
    -n argocd \
    -o jsonpath="{.data.password}" | base64 --decode)

echo ""
echo "========================================"
echo " ✅  ArgoCD installed!"
echo "========================================"
echo ""
echo " ArgoCD UI login:"
echo "   Username : admin"
echo "   Password : $ARGOCD_PASSWORD"
echo ""
echo " To open the UI, run this in a NEW terminal:"
echo "   kubectl port-forward svc/argocd-server -n argocd 8080:443"
echo "   Then open: https://localhost:8080"
echo "   (Accept the self-signed certificate warning)"
echo ""
echo " To deploy your app to ArgoCD:"
echo "   kubectl apply -f argocd/application.yaml"
echo ""
