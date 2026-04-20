# CI/CD on GCP: Jenkins + ArgoCD — Complete Learning Project

This repo teaches you a real-world CI/CD pipeline:
- **Jenkins** handles CI: build → test → push Docker image to GCP
- **ArgoCD** handles CD: watches this repo and deploys to GKE automatically

```
You push code → GitHub → Jenkins builds & tests → pushes image to Artifact Registry
                                                 → updates helm/values.yaml
                       ArgoCD detects change     → deploys new version to GKE
```

---

## Prerequisites — Install these first

| Tool | Install link |
|---|---|
| Docker Desktop | https://www.docker.com/products/docker-desktop |
| gcloud CLI | https://cloud.google.com/sdk/docs/install |
| kubectl | `gcloud components install kubectl` |
| Helm | https://helm.sh/docs/intro/install |
| Git | https://git-scm.com/downloads |

---

## Step 1 — Fork and clone this repo

```bash
# 1. Fork this repo on GitHub (click Fork button top-right)

# 2. Clone YOUR fork (replace with your GitHub username)
git clone https://github.com/YOUR_USERNAME/cicd-gcp-demo.git
cd cicd-gcp-demo

# 3. Open in VS Code
code .
```

---

## Step 2 — Generate the GCP Service Account JSON key

The JSON key is what allows Jenkins to push Docker images to GCP.
Follow these steps exactly.

### 2a. Log in to GCP

```bash
gcloud auth login
# A browser window opens — sign in with your Google account

gcloud config set project YOUR_PROJECT_ID
# Replace YOUR_PROJECT_ID with your actual GCP project ID
# Find it at: https://console.cloud.google.com → top dropdown
```

### 2b. Run the automated setup script

```bash
# Edit the script first — open scripts/01_gcp_setup.sh in VS Code
# Change line 12: PROJECT_ID="your-gcp-project-id"  ← put your real project ID

bash scripts/01_gcp_setup.sh
```

This script does all of these for you:
- Enables GCP APIs (Container, Artifact Registry, IAM)
- Creates a GKE cluster (2 nodes, e2-medium)
- Creates an Artifact Registry Docker repository
- Creates a Jenkins service account with correct permissions
- Downloads `jenkins-sa-key.json` to your project folder

### 2c. What the JSON key looks like

After the script runs you will have `jenkins-sa-key.json` in your project root:

```json
{
  "type": "service_account",
  "project_id": "your-project-id",
  "private_key_id": "abc123...",
  "private_key": "-----BEGIN RSA PRIVATE KEY-----\n...",
  "client_email": "jenkins-sa@your-project-id.iam.gserviceaccount.com",
  ...
}
```

**IMPORTANT:**
- This file gives full Artifact Registry + GKE access
- It is already in `.gitignore` — never commit it
- Keep a backup somewhere safe (Google Drive, password manager)

### 2d. Update the placeholder values in your files

Open each file below in VS Code and replace the placeholders:

**Jenkinsfile** (line 14-16):
```groovy
PROJECT_ID   = "your-gcp-project-id"    // ← your real project ID
REGION       = "us-central1"             // ← keep as-is unless you changed region
GITOPS_REPO  = "github.com/YOUR_USERNAME/cicd-gcp-demo.git"  // ← your GitHub username
```

**helm/values.yaml** (line 17):
```yaml
repository: us-central1-docker.pkg.dev/YOUR_PROJECT_ID/cicd-demo/flask-app
#                                        ^^^^^^^^^^^^^^ replace this
```

**argocd/application.yaml** (line 17):
```yaml
repoURL: https://github.com/YOUR_USERNAME/cicd-gcp-demo.git
#                                         ^^^^^^^^^^^^^^ replace this
```

---

## Step 3 — Set up Jenkins locally

### 3a. Start Jenkins

```bash
bash scripts/03_jenkins_setup.sh
```

Then open: **http://localhost:8081**

### 3b. Initial Jenkins setup (one time)

1. The script prints the initial admin password — paste it into the browser
2. Click **"Install suggested plugins"** — wait ~2 minutes
3. Create an admin user (remember this password!)
4. Click **"Save and Finish"** → **"Start using Jenkins"**

### 3c. Install additional required plugins

Go to: **Manage Jenkins → Plugins → Available plugins**

Search and install each of these (tick the checkbox, then click Install):

| Plugin name | Why it's needed |
|---|---|
| Pipeline | Reads your Jenkinsfile |
| Git | Clones your GitHub repo |
| GitHub Integration | Receives webhooks from GitHub |
| Credentials Binding | Injects secrets into pipeline stages |
| Docker Pipeline | Runs Docker commands in pipeline |
| Google Cloud SDK | Provides `gcloud` command in pipeline |
| Blue Ocean | (optional) nicer pipeline visualization |

After installing → click **"Restart Jenkins when no jobs are running"**

### 3d. Add credentials to Jenkins

Go to: **Manage Jenkins → Credentials → System → Global credentials → Add Credentials**

**Credential 1 — GCP service account key:**
```
Kind     : Secret file
File     : Upload jenkins-sa-key.json (the file from Step 2)
ID       : gcp-sa-key          ← must match exactly
Description: GCP Service Account Key for Jenkins
```

**Credential 2 — GitHub personal access token:**

First, create a GitHub PAT:
1. Go to GitHub → Settings → Developer settings → Personal access tokens → Tokens (classic)
2. Click "Generate new token (classic)"
3. Name: `jenkins-cicd`
4. Expiration: 90 days (or No expiration for learning)
5. Scopes: tick `repo` (full repo access)
6. Click "Generate token" — copy it immediately (you won't see it again)

Back in Jenkins:
```
Kind     : Username with password
Username : your-github-username
Password : ghp_xxxxxxxxxxxx   ← paste the PAT you just copied
ID       : github-creds        ← must match exactly
Description: GitHub PAT for pushing to GitOps repo
```

### 3e. Create the Jenkins pipeline job

1. Click **"New Item"**
2. Name: `cicd-gcp-demo`
3. Select **"Pipeline"** → click OK
4. Scroll to **"Pipeline"** section
5. Definition: **"Pipeline script from SCM"**
6. SCM: **Git**
7. Repository URL: `https://github.com/YOUR_USERNAME/cicd-gcp-demo.git`
8. Credentials: select `github-creds`
9. Branch: `*/main`
10. Script Path: `Jenkinsfile`
11. Click **Save**

### 3f. Set up GitHub webhook (so Jenkins runs on every push)

1. Go to your GitHub repo → **Settings → Webhooks → Add webhook**
2. Payload URL: `http://YOUR_JENKINS_IP:8081/github-webhook/`
   - If Jenkins is on your local machine, you need a public URL.
   - Use **ngrok** for this: `ngrok http 8081` → it gives you a public URL
   - Payload URL: `https://xxxx.ngrok.io/github-webhook/`
3. Content type: `application/json`
4. Events: **"Just the push event"**
5. Click **Add webhook**

**Test it:** Go to Jenkins → `cicd-gcp-demo` → **"Build Now"** — the first manual run verifies everything works.

---

## Step 4 — Set up ArgoCD

### 4a. Install ArgoCD on your GKE cluster

```bash
bash scripts/02_argocd_setup.sh
```

This installs ArgoCD and prints the admin password.

### 4b. Open the ArgoCD UI

In a **new terminal** (keep this running):
```bash
kubectl port-forward svc/argocd-server -n argocd 8080:443
```

Open: **https://localhost:8080**
- Username: `admin`
- Password: (printed by the setup script above)

If the password is gone, retrieve it again:
```bash
kubectl get secret argocd-initial-admin-secret \
  -n argocd \
  -o jsonpath="{.data.password}" | base64 --decode
echo ""
```

### 4c. Connect ArgoCD to your GitHub repo

In the ArgoCD UI:
1. Click **Settings** (gear icon) → **Repositories → Connect Repo**
2. Connection method: **HTTPS**
3. Repository URL: `https://github.com/YOUR_USERNAME/cicd-gcp-demo.git`
4. Username: your GitHub username
5. Password: your GitHub PAT (same one from Step 3d)
6. Click **Connect** — you should see a green "Successful" status

### 4d. Deploy the ArgoCD Application

```bash
kubectl apply -f argocd/application.yaml
```

Go to ArgoCD UI → **Applications** — you will see `flask-app` appear.
Click on it to see the deployment tree (Deployment → ReplicaSet → Pods).

First sync may show "OutOfSync" — click **Sync → Synchronize** to deploy.

### 4e. Get your app's public IP

```bash
kubectl get service flask-app
# Wait until EXTERNAL-IP is no longer <pending> (takes ~1 minute)
# Then open http://EXTERNAL-IP in your browser
```

---

## Step 5 — Test the full pipeline end-to-end

Now do your first real pipeline run:

```bash
# 1. Make a change to the app
# Open app/main.py, change the version string to "2.0.0"

# 2. Run local tests to make sure nothing is broken
bash scripts/04_local_test.sh

# 3. Commit and push
git add app/main.py
git commit -m "feat: bump version to 2.0.0"
git push origin main

# 4. Watch Jenkins at http://localhost:8081
#    You will see each stage run: Checkout → Tests → Build → Push → Update GitOps

# 5. Watch ArgoCD at https://localhost:8080
#    Within ~3 minutes it detects helm/values.yaml changed
#    It automatically deploys the new image to GKE

# 6. Verify the new version is live
kubectl get service flask-app   # get EXTERNAL-IP
curl http://EXTERNAL-IP/info    # should show "2.0.0"
```

---

## Practice exercises

Once everything is running, practise these to build confidence:

### Exercise 1 — Break the pipeline safely
```python
# In app/test_main.py, change:
assert resp.status_code == 200
# to:
assert resp.status_code == 500   # wrong on purpose
```
Push and watch Jenkins fail at the "Unit Tests" stage.
ArgoCD will NOT deploy because Jenkins never updates `values.yaml`.
Fix the test and push again — pipeline goes green.

### Exercise 2 — ArgoCD self-healing
```bash
# Manually delete a pod
kubectl delete pod -l app=flask-app

# Watch ArgoCD bring it back within seconds
kubectl get pods -w
```

### Exercise 3 — Manual rollback in ArgoCD
1. Open ArgoCD UI → `flask-app` → **History and Rollback**
2. Click on a previous deployment → **Rollback**
3. ArgoCD reverts to that exact image tag — no Jenkins needed

### Exercise 4 — Scale up
```yaml
# In helm/values.yaml, change:
replicaCount: 2
# to:
replicaCount: 4
```
Push to GitHub. Watch ArgoCD scale from 2 to 4 pods automatically.

### Exercise 5 — Disable auto-sync (manual sync practice)
```yaml
# In argocd/application.yaml, comment out the automated block:
# syncPolicy:
#   automated:
#     prune: true
#     selfHeal: true
```
Push a code change — ArgoCD will show "OutOfSync" but wait for you to click Sync manually.

---

## Project file map

```
cicd-gcp-demo/
├── app/
│   ├── main.py              Flask web app (the thing being deployed)
│   ├── test_main.py         Unit tests (Jenkins runs these)
│   ├── requirements.txt     Python dependencies
│   └── Dockerfile           Builds the container image
│
├── Jenkinsfile              CI pipeline: test → build → push → update git
│
├── helm/                    GitOps repo — ArgoCD watches this folder
│   ├── Chart.yaml           Helm chart metadata
│   ├── values.yaml          ← Jenkins updates `tag:` here on every build
│   └── templates/
│       ├── deployment.yaml  Kubernetes Deployment
│       └── service.yaml     Kubernetes Service (LoadBalancer)
│
├── argocd/
│   └── application.yaml     Tells ArgoCD which repo/path/cluster to use
│
├── jenkins/
│   └── docker-compose.yml   Runs Jenkins locally via Docker
│
├── scripts/
│   ├── 01_gcp_setup.sh      Creates GKE cluster, Artifact Registry, SA key
│   ├── 02_argocd_setup.sh   Installs ArgoCD on the cluster
│   ├── 03_jenkins_setup.sh  Starts Jenkins and prints setup instructions
│   └── 04_local_test.sh     Tests the app locally before pushing
│
└── .gitignore               Excludes jenkins-sa-key.json from git
```

---

## Troubleshooting

**Jenkins can't push to Artifact Registry**
- Check the `gcp-sa-key` credential has the `jenkins-sa-key.json` file uploaded
- Verify the service account has `roles/artifactregistry.writer` in IAM

**ArgoCD shows "OutOfSync" but won't auto-sync**
- Check `argocd/application.yaml` has `automated: prune: true selfHeal: true`
- Re-apply: `kubectl apply -f argocd/application.yaml`

**`helm/values.yaml` not updating after Jenkins runs**
- Check `github-creds` credential has your GitHub username + valid PAT
- The PAT must have `repo` scope

**GKE pods stuck in `ImagePullBackOff`**
- The cluster can't pull from Artifact Registry
- Fix: `gcloud container clusters get-credentials cicd-demo-cluster --zone us-central1-a`
- Then re-apply: `kubectl apply -f helm/`

**ArgoCD password lost**
```bash
kubectl get secret argocd-initial-admin-secret -n argocd \
  -o jsonpath="{.data.password}" | base64 --decode && echo
```
