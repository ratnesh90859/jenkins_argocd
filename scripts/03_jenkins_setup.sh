#!/bin/bash
# ============================================================
# scripts/03_jenkins_setup.sh
# Starts Jenkins locally via Docker and installs required plugins.
# Run from the project root.
# ============================================================

set -e

echo "========================================"
echo " Jenkins Local Setup"
echo "========================================"

# 1. Start Jenkins
echo ""
echo "[1/3] Starting Jenkins via Docker Compose..."
docker compose -f jenkins/docker-compose.yml up -d

echo "  Waiting 30 seconds for Jenkins to initialize..."
sleep 30

# 2. Get initial admin password
echo ""
echo "[2/3] Retrieving Jenkins initial admin password..."
JENKINS_PASSWORD=$(docker exec jenkins \
    cat /var/jenkins_home/secrets/initialAdminPassword 2>/dev/null || echo "NOT_READY")

if [ "$JENKINS_PASSWORD" == "NOT_READY" ]; then
    echo "  Jenkins is still starting. Wait 30 more seconds then run:"
    echo "  docker exec jenkins cat /var/jenkins_home/secrets/initialAdminPassword"
else
    echo ""
    echo "========================================"
    echo " ✅  Jenkins is running!"
    echo "========================================"
    echo ""
    echo " Jenkins UI: http://localhost:8081"
    echo " Initial admin password: $JENKINS_PASSWORD"
fi

# 3. Print plugin installation instructions
echo ""
echo "[3/3] Required Jenkins plugins to install:"
echo "========================================"
echo ""
echo " Go to: http://localhost:8081"
echo " → Manage Jenkins → Plugins → Available plugins"
echo " Search and install these:"
echo ""
echo "  ✓ Pipeline"
echo "  ✓ Git"
echo "  ✓ GitHub Integration"
echo "  ✓ Credentials Binding"
echo "  ✓ Docker Pipeline"
echo "  ✓ Google Cloud SDK (gcloud plugin)"
echo "  ✓ Blue Ocean (optional, for nice UI)"
echo ""
echo " After plugins install → restart Jenkins when prompted."
echo ""
echo " Then go to: Manage Jenkins → Credentials → System → Global"
echo " Add two credentials:"
echo "   1. ID: gcp-sa-key    | Type: Secret file   | File: jenkins-sa-key.json"
echo "   2. ID: github-creds  | Type: Username+Pass  | GitHub user + PAT token"
echo ""
