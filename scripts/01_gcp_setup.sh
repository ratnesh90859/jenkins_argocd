#!/bin/bash
# ============================================================
# scripts/01_gcp_setup.sh
# Run this script ONCE to set up all GCP resources.
# Usage:  bash scripts/01_gcp_setup.sh
# ============================================================

set -e  # Exit on any error

# ── EDIT THESE THREE LINES ───────────────────────────────────
PROJECT_ID="calm-method-484715-e9"
REGION="us-central1"
ZONE="us-central1-a"
# ─────────────────────────────────────────────────────────────

SA_NAME="jenkins-sa"
SA_EMAIL="${SA_NAME}@${PROJECT_ID}.iam.gserviceaccount.com"
CLUSTER_NAME="cicd-demo-cluster"
AR_REPO="cicd-demo"

echo "========================================"
echo " GCP CI/CD Setup Script"
echo " Project : $PROJECT_ID"
echo " Region  : $REGION"
echo "========================================"

# 1. Set active project
echo ""
echo "[1/7] Setting active GCP project..."
gcloud config set project $PROJECT_ID

# 2. Enable required APIs
echo ""
echo "[2/7] Enabling GCP APIs (this takes ~1 minute)..."
gcloud services enable \
    container.googleapis.com \
    artifactregistry.googleapis.com \
    iam.googleapis.com \
    --quiet

echo "  APIs enabled."

# 3. Create GKE cluster
echo ""
echo "[3/7] Creating GKE cluster '${CLUSTER_NAME}'..."
echo "  (This takes 3-5 minutes)"
gcloud container clusters create $CLUSTER_NAME \
    --zone $ZONE \
    --num-nodes 2 \
    --machine-type e2-medium \
    --disk-size 20GB \
    --no-enable-autoupgrade \
    --quiet

echo "  Cluster created."

# 4. Get kubectl credentials
echo ""
echo "[4/7] Configuring kubectl..."
gcloud container clusters get-credentials $CLUSTER_NAME --zone $ZONE
echo "  kubectl configured. Test with: kubectl get nodes"

# 5. Create Artifact Registry repo
echo ""
echo "[5/7] Creating Artifact Registry repository '${AR_REPO}'..."
gcloud artifacts repositories create $AR_REPO \
    --repository-format=docker \
    --location=$REGION \
    --description="Docker images for cicd-gcp-demo" \
    --quiet

echo "  Registry: ${REGION}-docker.pkg.dev/${PROJECT_ID}/${AR_REPO}"

# 6. Create Jenkins service account
echo ""
echo "[6/7] Creating Jenkins service account..."
gcloud iam service-accounts create $SA_NAME \
    --display-name "Jenkins CI Service Account" \
    --quiet 2>/dev/null || echo "  Service account already exists, skipping."

# Grant Artifact Registry writer
gcloud projects add-iam-policy-binding $PROJECT_ID \
    --member="serviceAccount:${SA_EMAIL}" \
    --role="roles/artifactregistry.writer" \
    --quiet

# Grant GKE developer (for future kubectl deploys from Jenkins)
gcloud projects add-iam-policy-binding $PROJECT_ID \
    --member="serviceAccount:${SA_EMAIL}" \
    --role="roles/container.developer" \
    --quiet

echo "  Service account '${SA_EMAIL}' created with roles."

# 7. Download JSON key
echo ""
echo "[7/7] Downloading service account JSON key..."
gcloud iam service-accounts keys create jenkins-sa-key.json \
    --iam-account=$SA_EMAIL

echo ""
echo "========================================"
echo " ✅  Setup complete!"
echo "========================================"
echo ""
echo " NEXT STEPS:"
echo "  1. Upload 'jenkins-sa-key.json' to Jenkins credentials (ID: gcp-sa-key)"
echo "  2. Update helm/values.yaml → replace 'your-gcp-project-id' with: $PROJECT_ID"
echo "  3. Update Jenkinsfile → replace PROJECT_ID and GITOPS_REPO"
echo "  4. Update argocd/application.yaml → replace repo URL"
echo ""
echo " JSON key saved to: $(pwd)/jenkins-sa-key.json"
echo " ⚠️  Keep this file secret — add to .gitignore!"
echo ""
