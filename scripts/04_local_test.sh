#!/bin/bash
# ============================================================
# scripts/04_local_test.sh
# Test the app locally before pushing to GitHub.
# ============================================================

set -e

echo "========================================"
echo " Local App Test"
echo "========================================"

# 1. Run unit tests
echo ""
echo "[1/3] Running unit tests..."
cd app
pip install -r requirements.txt -q
pytest test_main.py -v
cd ..

# 2. Build Docker image locally
echo ""
echo "[2/3] Building Docker image locally..."
docker build -t flask-app:local ./app
echo "  Image built: flask-app:local"

# 3. Run and test the container
echo ""
echo "[3/3] Starting container and testing endpoints..."
docker run -d --name flask-test -p 8082:8080 flask-app:local
sleep 3

echo "  Testing GET /"
curl -sf http://localhost:8082/ | python3 -m json.tool

echo "  Testing GET /health"
curl -sf http://localhost:8082/health | python3 -m json.tool

echo "  Testing GET /info"
curl -sf http://localhost:8082/info | python3 -m json.tool

# Cleanup
docker stop flask-test && docker rm flask-test

echo ""
echo "========================================"
echo " ✅  All local tests passed!"
echo " Safe to push to GitHub."
echo "========================================"
