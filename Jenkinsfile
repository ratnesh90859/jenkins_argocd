// ============================================================
// Jenkinsfile — CI Pipeline for cicd-gcp-demo
// ============================================================
// BEFORE RUNNING: Set these in Jenkins → Manage Jenkins → Credentials
//   gcp-sa-key   : Secret File  → your jenkins-sa-key.json
//   github-creds : Username + Password → GitHub user + PAT token
// ============================================================

pipeline {
    agent any

    environment {
        // ── Change these three lines to match your project ──
        PROJECT_ID   = "calm-method-484715-e9"
        REGION       = "us-central1"
        GITOPS_REPO  = "github.com/ratnesh90859/jenkins_argocd.git"
        // ────────────────────────────────────────────────────

        REPO_NAME    = "cicd-demo"          // Artifact Registry repository name
        IMAGE_NAME   = "flask-app"          // Docker image name
        GCP_SA_KEY   = "gcp-sa-key"         // Jenkins credential ID (JSON key file)
        GIT_CREDS    = "github-creds"       // Jenkins credential ID (GitHub PAT)
    }

    stages {

        // ── Stage 1: Checkout ──────────────────────────────
        stage("Checkout") {
            steps {
                echo "Checking out source code..."
                checkout scm
                // Save short git hash for image tagging
                script {
                    env.GIT_SHORT = sh(
                        script: "git rev-parse --short HEAD",
                        returnStdout: true
                    ).trim()
                    env.IMAGE_TAG    = "${env.BUILD_NUMBER}-${env.GIT_SHORT}"
                    env.FULL_IMAGE   = "${REGION}-docker.pkg.dev/${PROJECT_ID}/${REPO_NAME}/${IMAGE_NAME}:${env.IMAGE_TAG}"
                    env.LATEST_IMAGE = "${REGION}-docker.pkg.dev/${PROJECT_ID}/${REPO_NAME}/${IMAGE_NAME}:latest"
                    echo "Image tag will be: ${env.IMAGE_TAG}"
                }
            }
        }

        // ── Stage 2: Run unit tests ────────────────────────
        stage("Unit Tests") {
            steps {
                echo "Running unit tests..."
                sh """
                    cd app
                    pip install -r requirements.txt -q
                    pytest test_main.py -v
                """
            }
        }

        // ── Stage 3: Build Docker image ────────────────────
        stage("Build Docker Image") {
            steps {
                echo "Building Docker image: ${env.FULL_IMAGE}"
                sh "docker build -t ${env.FULL_IMAGE} -t ${env.LATEST_IMAGE} ./app"
            }
        }

        // ── Stage 4: Push to Artifact Registry ────────────
        stage("Push to Artifact Registry") {
            steps {
                echo "Authenticating with GCP and pushing image..."
                withCredentials([file(credentialsId: GCP_SA_KEY, variable: "KEY_FILE")]) {
                    sh """
                        gcloud auth activate-service-account --key-file=\$KEY_FILE
                        gcloud auth configure-docker ${REGION}-docker.pkg.dev --quiet
                        docker push ${env.FULL_IMAGE}
                        docker push ${env.LATEST_IMAGE}
                        echo "Pushed: ${env.FULL_IMAGE}"
                    """
                }
            }
        }

        // ── Stage 5: Update GitOps repo (triggers ArgoCD) ─
        stage("Update GitOps Repo") {
            steps {
                echo "Updating helm/values.yaml with new image tag..."
                withCredentials([usernamePassword(
                    credentialsId: GIT_CREDS,
                    usernameVariable: "GIT_USER",
                    passwordVariable: "GIT_TOKEN"
                )]) {
                    sh """
                        git config user.email "jenkins@ci.local"
                        git config user.name "Jenkins CI"

                        # Replace the tag line in values.yaml
                        sed -i 's|^  tag:.*|  tag: "${env.IMAGE_TAG}"|' helm/values.yaml

                        git add helm/values.yaml
                        git commit -m "ci: update image to ${env.IMAGE_TAG} [skip ci]"

                        # Push using token auth
                        git push https://\${GIT_USER}:\${GIT_TOKEN}@${GITOPS_REPO} HEAD:main
                        echo "GitOps repo updated — ArgoCD will sync shortly"
                    """
                }
            }
        }
    }

    post {
        success {
            echo """
            ✅ Pipeline SUCCEEDED
            Image : ${env.FULL_IMAGE}
            Tag   : ${env.IMAGE_TAG}
            ArgoCD will deploy automatically within ~3 minutes.
            """
        }
        failure {
            echo "❌ Pipeline FAILED — check the stage logs above"
        }
        always {
            // Clean up local Docker images to save disk
            sh "docker rmi ${env.FULL_IMAGE} ${env.LATEST_IMAGE} || true"
        }
    }
}
