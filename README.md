<div align="center">

# 🛡️ AWS DevSecOps FastAPI Pipeline

### *Shift-Left Security, Hardened Containers & Automated Immutable Deployments on AWS ECS Fargate*

[![Python 3.12](https://img.shields.io/badge/Python-3.12-3776AB?style=for-the-badge&logo=python&logoColor=white)](https://www.python.org/)
[![FastAPI](https://img.shields.io/badge/FastAPI-0.165.2-009688?style=for-the-badge&logo=fastapi&logoColor=white)](https://fastapi.tiangolo.com/)
[![Docker](https://img.shields.io/badge/Docker-Multi--Stage_Hardened-2496ED?style=for-the-badge&logo=docker&logoColor=white)](https://www.docker.com/)
[![Terraform](https://img.shields.io/badge/Terraform-%3E%3D1.7.0-7B42BC?style=for-the-badge&logo=terraform&logoColor=white)](https://www.terraform.io/)
[![AWS ECS Fargate](https://img.shields.io/badge/AWS-ECS_Fargate_%7C_ECR_%7C_SSM-FF9900?style=for-the-badge&logo=amazonwebservices&logoColor=white)](https://aws.amazon.com/ecs/)
[![GitHub Actions](https://img.shields.io/badge/CI%2FCD-5--Gate_DevSecOps-2088FF?style=for-the-badge&logo=githubactions&logoColor=white)](https://github.com/GehanLiyanage2002/aws-devsecops-fastapi-pipeline/actions)

<br />

**Every commit. Five automated security gates. Zero unverified images in production.**

[Architecture](#-system--pipeline-architecture) •
[Security Gates](#-the-5-gate-shift-left-devsecops-pipeline) •
[API Reference](#-api-reference) •
[Local Setup](#-local-development--verification) •
[AWS Deployment](#-aws-provisioning--cicd-deployment) •
[Production Roadmap](#-production-hardening-roadmap)

</div>

---

## 📖 Overview

**AWS DevSecOps FastAPI Pipeline** is an end-to-end reference implementation demonstrating how to build, scan, harden, provision, and deploy a containerized Python microservice on **AWS ECS Fargate** using **Shift-Left Security** and **Defense-in-Depth** engineering principles.

Rather than bolting security checks on after deployment, this repository enforces **five automated quality and security gates** in GitHub Actions—catching leaked secrets, insecure Python code, Terraform misconfigurations, and fixable container OS/library CVEs **before** an image is ever pushed to Amazon ECR or rolled out to ECS Fargate.

### Key Highlights

- **🔒 Shift-Left Security Automation:** Parallel PR checks via **Gitleaks** (secret detection), **Bandit** (Python SAST), **Pytest** (unit testing), and **Trivy** (Terraform IaC & container image CVE scanning).
- **📦 Hardened Multi-Stage Container:** Isolated dependency builder, OS-level security patching at build time, non-root execution (`appuser`), and native container `HEALTHCHECK`.
- **🏷️ Immutable Artifact Provenance:** Docker images are tagged with the exact 7-character Git commit SHA and stored in an **immutable**, encrypted, scan-on-push **Amazon ECR** repository.
- **☁️ Infrastructure as Code (Terraform):** Reproducible, cost-conscious AWS architecture with **least-privilege IAM**, strictly scoped VPC Security Groups, **AWS SSM Parameter Store (`SecureString`)** runtime secret injection, and **CloudWatch Container Insights**.
- **🚀 Zero-Drift Continuous Deployment:** GitHub Actions dynamically registers a new ECS Task Definition revision pointing to the verified commit-SHA image while Terraform ignores `task_definition` lifecycle drift.

---

## 📑 Table of Contents

- [Overview](#-overview)
- [System & Pipeline Architecture](#-system--pipeline-architecture)
- [The 5-Gate Shift-Left DevSecOps Pipeline](#-the-5-gate-shift-left-devsecops-pipeline)
- [Defense-in-Depth Security Matrix](#-defense-in-depth-security-matrix)
- [Repository Structure](#-repository-structure)
- [API Reference](#-api-reference)
- [AWS Infrastructure & Cost Profile](#-aws-infrastructure--cost-profile)
- [Local Development & Verification](#-local-development--verification)
- [AWS Provisioning & CI/CD Deployment](#-aws-provisioning--cicd-deployment)
- [Production Hardening Roadmap](#-production-hardening-roadmap)
- [Teardown & Cleanup](#-teardown--cleanup)

---

## 🏗️ System & Pipeline Architecture

### 1. Shift-Left 5-Gate CI/CD Workflow

Pull requests run Gates **1 through 4** to validate security and build integrity without touching production. Pushes to `main` unlock **Gate 5**, pushing the verified SHA-tagged image to Amazon ECR and rolling it out to AWS ECS Fargate.

```mermaid
flowchart TD
    Trigger["⚡ Git Push / Pull Request to main"]

    subgraph Parallel["Fast Parallel Shift-Left Gates (Run on Every PR & Push)"]
        direction LR
        G1["🔑 Gate 1: Secret Scan<br/>Gitleaks (Full Git History)"]
        G2["🧪 Gate 2: SAST & Tests<br/>Pytest + Bandit (-ll)"]
        G3["☁️ Gate 3: IaC Security<br/>Trivy Config (./terraform)"]
    end

    Trigger --> G1 & G2 & G3

    Build["🐳 Build Hardened Image Locally<br/>Multi-stage Python 3.12-slim<br/>Tag: ecr-repo:&lt;7-char-SHA&gt;"]

    G1 & G2 & G3 -->|"All Gates Pass"| Build

    G4["🛡️ Gate 4: Container CVE Scan<br/>Trivy Image Scan (OS + Libraries)<br/>Fail on Fixable HIGH / CRITICAL"]

    Build --> G4

    BranchCheck{"Push to main?"}
    G4 -->|"Zero Fixable HIGH/CRITICAL CVEs"| BranchCheck

    PRDone["✅ PR Verified<br/>(No Push / No Deploy)"]
    PushECR["📦 Push Immutable Image<br/>Amazon ECR (AES256 + Scan-on-Push)"]
    G5["🚀 Gate 5: ECS Fargate Rollout<br/>Patch Task Def with jq → Register Revision<br/>→ Force New ECS Deployment"]

    BranchCheck -->|"No (Pull Request)"| PRDone
    BranchCheck -->|"Yes (main Push)"| PushECR --> G5
```

### 2. AWS Cloud Runtime Architecture

```mermaid
flowchart LR
    Client["🌐 HTTP Client"] -->|"TCP :8000<br/>(SG Inbound Rule)"| Fargate

    subgraph AWS["AWS Cloud (ap-southeast-2)"]
        subgraph VPC["Default VPC + Security Group (devsecops-fastapi-sg)"]
            Fargate["⚡ ECS Fargate Task<br/>0.25 vCPU / 0.5 GB RAM<br/>Container: fastapi-app<br/>User: appuser (non-root)"]
        end

        IAM["🪪 IAM Execution Role<br/>devsecops-fastapi-ecs-exec-role<br/>(Least-Privilege Policy)"]
        ECR["📦 Amazon ECR<br/>devsecops-fastapi<br/>Immutable Tags | AES256"]
        SSM["🔐 AWS SSM Parameter Store<br/>/devsecops-fastapi/app-api-key<br/>(SecureString)"]
        CW["📊 Amazon CloudWatch<br/>/ecs/devsecops-fastapi<br/>7-Day Retention + Container Insights"]

        Fargate -.->|"Assumes"| IAM
        IAM -->|"Pull Verified Image<br/>(TCP :443 Egress)"| ECR
        IAM -->|"ssm:GetParameters<br/>(Exact ARN Scope)"| SSM
        Fargate -->|"awslogs Driver"| CW
    end
```

---

## 🚦 The 5-Gate Shift-Left DevSecOps Pipeline

Defined in [`.github/workflows/devsecops-pipeline.yml`](.github/workflows/devsecops-pipeline.yml), every change passes through deterministic fail-fast controls:

| Gate | Job / Step | Tooling | Enforcement Policy | Trigger Scope |
| :--- | :--- | :--- | :--- | :--- |
| **Gate 1** | **Secret Scanning** | `gitleaks/gitleaks-action@v3` | Scans entire commit history (`fetch-depth: 0`) for API keys, tokens, and private keys. | Every PR & `main` push |
| **Gate 2** | **Unit Tests & Python SAST** | `pytest` + `bandit` | Runs FastAPI test suite, then scans `app/` (excluding tests) and **fails on Medium/High severity** (`-ll`). | Every PR & `main` push |
| **Gate 3** | **Terraform IaC Misconfiguration** | `aquasecurity/trivy-action@v0.36.0` | Audits `./terraform` for AWS security anti-patterns; **fails on `HIGH` & `CRITICAL`** (`exit-code: 1`). | Every PR & `main` push |
| **Gate 4** | **Container Vulnerability Scan** | `aquasecurity/trivy-action@v0.36.0` | Builds the Docker image locally **before pushing** and blocks any fixable OS or Python library `HIGH`/`CRITICAL` CVE (`ignore-unfixed: true`). | After Gates 1–3 pass |
| **Gate 5** | **Immutable ECR Push & ECS Rollout** | AWS CLI + `jq` | Pushes commit-SHA image to ECR, downloads current ECS task definition, updates only the container image URI, registers a new revision, and forces an ECS Fargate deployment. | `main` branch pushes only |

---

## 🔐 Defense-in-Depth Security Matrix

Security is layered across code, container, infrastructure, and runtime boundaries:

| Security Layer | Control Implemented | Source Reference |
| :--- | :--- | :--- |
| **Source Code** | Full-history secret scanning (Gitleaks) + Python static analysis (Bandit `-ll`). | [`devsecops-pipeline.yml`](.github/workflows/devsecops-pipeline.yml) |
| **Container Build** | Multi-stage build isolating `pip install` artifacts from the final runtime image (`python:3.12-slim`). | [`app/Dockerfile`](app/Dockerfile) |
| **OS Patching** | Runs `apt-get update && apt-get upgrade -y --no-install-recommends` and purges apt lists to eliminate base-image CVEs. | [`app/Dockerfile`](app/Dockerfile) |
| **Least-Privilege Runtime** | Dedicated system user & group (`appuser` / `appgroup`); container never runs as `root`. | [`app/Dockerfile`](app/Dockerfile) |
| **Container Health** | Native Python `HEALTHCHECK` probing `http://127.0.0.1:8000/healthz` every 30s (no `curl`/`wget` attack surface added). | [`app/Dockerfile`](app/Dockerfile) |
| **Registry Security** | Amazon ECR configured with `IMMUTABLE` image tags, `scan_on_push = true`, and `AES256` encryption at rest. | [`terraform/main.tf`](terraform/main.tf) |
| **Runtime Secrets** | `APP_API_KEY` injected dynamically by ECS from an encrypted AWS SSM `SecureString`; API exposes only a masked preview (first 3 chars + length). | [`terraform/main.tf`](terraform/main.tf), [`app/main.py`](app/main.py) |
| **IAM Least Privilege** | Inline policy grants `ssm:GetParameters` strictly on the single SSM parameter ARN—no wildcard (`*`) resource access. | [`terraform/main.tf`](terraform/main.tf) |
| **Network Segmentation** | Security Group restricts inbound traffic exclusively to TCP `8000` and outbound traffic exclusively to TCP `443` (HTTPS for ECR & SSM). | [`terraform/main.tf`](terraform/main.tf) |
| **Audited IaC Exceptions** | Justified inline `trivy:ignore` rules (`AVD-AWS-0107`, `AVD-AWS-0104`) document intentional public demo ingress and NAT-free HTTPS egress. | [`terraform/main.tf`](terraform/main.tf) |

---

## 📂 Repository Structure

```text
aws-devsecops-fastapi-pipeline/
├── .github/
│   └── workflows/
│       └── devsecops-pipeline.yml   # 5-Gate Shift-Left CI/CD & ECS Fargate deploy workflow
├── app/
│   ├── Dockerfile                   # Hardened multi-stage Python 3.12 non-root container
│   ├── main.py                      # FastAPI service (/healthz, /api/info, /api/secret-status)
│   ├── requirements.txt             # Pinned FastAPI, Starlette, Uvicorn, Pytest & HTTPX deps
│   └── test_main.py                 # FastAPI TestClient unit tests
├── terraform/
│   ├── main.tf                      # ECR, SSM SecureString, IAM, SG, CloudWatch & ECS Fargate
│   └── providers.tf                 # Terraform >= 1.7.0 & AWS provider ~> 5.0 config
├── .gitignore                       # Ignores .terraform/, *.tfstate, __pycache__/, .venv/
└── README.md                        # Project documentation
```

---

## 📡 API Reference

The FastAPI microservice (`app/main.py`) exposes three endpoints on port **`8000`** (interactive OpenAPI docs are automatically available at `/docs` and `/redoc`):

### 1. Health Check — `GET /healthz`
Used by Docker `HEALTHCHECK` and uptime monitoring to verify service readiness.

```bash
curl -s http://localhost:8000/healthz | jq
```

```json
{
  "status": "HEALTHY",
  "timestamp": "2026-12-09T14:00:00.123456+00:00"
}
```

### 2. Service Metadata — `GET /api/info`
Returns service identity, active runtime environment (`APP_ENV`, set to `aws-ecs-fargate` in ECS), version (`APP_VERSION`), and security posture metadata.

```bash
curl -s http://localhost:8000/api/info | jq
```

```json
{
  "service": "aws-devsecops-fastapi",
  "environment": "aws-ecs-fargate",
  "version": "v1.0.0",
  "security_posture": "Non-root container + AWS Secrets Manager injection"
}
```

### 3. Runtime Secret Verification — `GET /api/secret-status`
Verifies that `APP_API_KEY` was dynamically injected into the container at runtime **without ever leaking the raw secret value**. Returns HTTP `500` (`Runtime secret not injected`) if the environment variable is absent.

```bash
curl -s http://localhost:8000/api/secret-status | jq
```

```json
{
  "secret_injected": true,
  "source": "AWS Secrets Manager",
  "masked_preview": "pro*** (length: 26)"
}
```

> **Note:** In [`terraform/main.tf`](terraform/main.tf), `APP_API_KEY` is provisioned via **AWS SSM Parameter Store (`SecureString`)** (Standard Tier — $0 Always Free) and injected natively into ECS Fargate via the `secrets` block in the task definition, providing equivalent KMS-encrypted runtime secret injection without the monthly AWS Secrets Manager per-secret fee.

---

## ☁️ AWS Infrastructure & Cost Profile

Provisioned via [`terraform/main.tf`](terraform/main.tf) in **`ap-southeast-2`** (Sydney) by default:

| Resource | Logical Name | Configuration & Security Details | Cost Optimization |
| :--- | :--- | :--- | :--- |
| **Amazon ECR** | `devsecops-fastapi` | Immutable tags, `scan_on_push = true`, `AES256` encryption, `force_delete = true`. | Pay only for image storage (~minimal MBs). |
| **AWS SSM Parameter** | `/devsecops-fastapi/app-api-key` | KMS-encrypted `SecureString` injected into ECS as `APP_API_KEY`. | **Standard Tier ($0 Always Free)**. |
| **CloudWatch Logs** | `/ecs/devsecops-fastapi` | Centralized container stdout/stderr via `awslogs` driver; 7-day retention. | **5 GB/month Always Free**. |
| **IAM Execution Role** | `devsecops-fastapi-ecs-exec-role` | `AmazonECSTaskExecutionRolePolicy` + scoped inline `ssm:GetParameters` ARN policy. | **$0 (Free)**. |
| **Security Group** | `devsecops-fastapi-sg` | Inbound TCP `8000` only; Outbound TCP `443` only. | **$0 (Free)**. |
| **ECS Cluster & Fargate** | `devsecops-fastapi-cluster` / `devsecops-fastapi-service` | `awsvpc`, `0.25 vCPU` (`256`), `0.5 GB RAM` (`512`), Container Insights enabled, `assign_public_ip = true`. | Smallest Fargate tier; avoids ~$32/mo NAT Gateway cost for demo environments. |

---

## 💻 Local Development & Verification

### Prerequisites

- **Python 3.12+**
- **Docker** (for container builds and local runtime testing)
- *(Optional)* **Trivy** and **Gitleaks** CLIs to run Gates 1, 3, and 4 locally before pushing

### 1. Run the FastAPI App & Unit Tests Locally

```bash
# Clone the repository
git clone https://github.com/GehanLiyanage2002/aws-devsecops-fastapi-pipeline.git
cd aws-devsecops-fastapi-pipeline

# Create and activate a virtual environment
python -m venv .venv
# Linux / macOS:
source .venv/bin/activate
# Windows (PowerShell):
.\.venv\Scripts\Activate.ps1

# Install application dependencies and Bandit SAST
pip install -r app/requirements.txt bandit

# Run Gate 2 locally: Unit tests & Bandit SAST
pytest app/test_main.py -v
bandit -r app/ -x app/test_main.py -ll

# Start the API locally with a test runtime secret
# Linux / macOS:
APP_API_KEY="local_dev_secret_12345" uvicorn main:app --app-dir app --reload --port 8000
# Windows (PowerShell):
$env:APP_API_KEY="local_dev_secret_12345"; uvicorn main:app --app-dir app --reload --port 8000
```

### 2. Build & Test the Hardened Container Locally

```bash
# Build the multi-stage non-root Docker image
docker build -t devsecops-fastapi:local ./app

# Verify the container executes as non-root (expected output: appuser)
docker run --rm devsecops-fastapi:local whoami

# Run the container with an injected secret
docker run --rm -p 8000:8000 \
  -e APP_ENV="local-docker" \
  -e APP_API_KEY="local_container_secret_9876" \
  devsecops-fastapi:local
```

### 3. Run Local Trivy Security Scans (Gates 3 & 4)

```bash
# Gate 3: Scan Terraform IaC for HIGH/CRITICAL misconfigurations
trivy config ./terraform --severity HIGH,CRITICAL --exit-code 1

# Gate 4: Scan local container image for fixable HIGH/CRITICAL CVEs
trivy image devsecops-fastapi:local --ignore-unfixed --vuln-type os,library --severity HIGH,CRITICAL --exit-code 1
```

---

## 🚀 AWS Provisioning & CI/CD Deployment

### Prerequisites

- **AWS Account** with credentials configured locally (`aws configure`)
- **Terraform >= 1.7.0**
- **AWS CLI v2** and **`jq`**

### Step 1: Provision AWS Infrastructure with Terraform

> [!WARNING]
> Before deploying outside of a sandbox/demo environment, replace the placeholder secret value in [`terraform/main.tf`](terraform/main.tf) (or inject it via an external `TF_VAR_` / out-of-band SSM update) so real credentials are never committed to version control.

```bash
cd terraform

# Initialize AWS provider plugins
terraform init

# Preview planned infrastructure changes
terraform plan

# Provision ECR, SSM Parameter, IAM Role, Security Group, CloudWatch & ECS Fargate
terraform apply
```

Terraform outputs the `ecr_repository_url` once provisioning finishes.

> **Bootstrap Note:** The initial ECS Task Definition references `${aws_ecr_repository.app.repository_url}:bootstrap`. Once you trigger the GitHub Actions pipeline in Step 3, Gate 5 builds, scans, pushes the first real SHA-tagged image, registers a new Task Definition revision, and replaces the bootstrap task automatically.

### Step 2: Configure GitHub Repository Secrets

In your GitHub repository, navigate to **Settings → Secrets and variables → Actions** and add:

| Secret Name | Purpose |
| :--- | :--- |
| `AWS_ACCESS_KEY_ID` | IAM access key with permissions for ECR push and ECS task definition / service updates. |
| `AWS_SECRET_ACCESS_KEY` | Corresponding IAM secret key. |

*(Optional)* If you deployed to a different AWS region or renamed resources, update the `env:` block at the top of [`.github/workflows/devsecops-pipeline.yml`](.github/workflows/devsecops-pipeline.yml):

```yaml
env:
  AWS_REGION: ap-southeast-2
  ECR_REPOSITORY: devsecops-fastapi
  ECS_CLUSTER: devsecops-fastapi-cluster
  ECS_SERVICE: devsecops-fastapi-service
  ECS_TASK_FAMILY: devsecops-fastapi
```

### Step 3: Trigger the 5-Gate DevSecOps Pipeline

Push a commit (or open and merge a Pull Request) to `main`:

```bash
git push origin main
```

Watch the **Actions** tab in GitHub as Gates 1–3 run in parallel, followed by Gate 4 (local Docker build + Trivy CVE verification) and Gate 5 (immutable ECR push + ECS Fargate deployment).

### Step 4: Verify the Live ECS Fargate Deployment

Retrieve the running Fargate task's public IP address via AWS CLI and probe the endpoints:

```bash
# 1. Get running task ARN
TASK_ARN=$(aws ecs list-tasks \
  --region ap-southeast-2 \
  --cluster devsecops-fastapi-cluster \
  --service-name devsecops-fastapi-service \
  --query 'taskArns[0]' --output text)

# 2. Extract the Elastic Network Interface (ENI) ID
ENI_ID=$(aws ecs describe-tasks \
  --region ap-southeast-2 \
  --cluster devsecops-fastapi-cluster \
  --tasks "$TASK_ARN" \
  --query 'tasks[0].attachments[0].details[?name==`networkInterfaceId`].value' --output text)

# 3. Resolve the task's Public IP
PUBLIC_IP=$(aws ec2 describe-network-interfaces \
  --region ap-southeast-2 \
  --network-interface-ids "$ENI_ID" \
  --query 'NetworkInterfaces[0].Association.PublicIp' --output text)

echo "Live FastAPI Endpoint: http://${PUBLIC_IP}:8000"

# 4. Verify all three endpoints
curl -s "http://${PUBLIC_IP}:8000/healthz" | jq
curl -s "http://${PUBLIC_IP}:8000/api/info" | jq
curl -s "http://${PUBLIC_IP}:8000/api/secret-status" | jq
```

---

## 🛠️ Production Hardening Roadmap

This repository is intentionally streamlined for clarity and AWS Free-Tier / low-cost experimentation. When promoting this pattern to enterprise production workloads, consider the following upgrades:

- **🔑 GitHub OIDC Federation:** Replace static `AWS_ACCESS_KEY_ID` / `AWS_SECRET_ACCESS_KEY` secrets with short-lived AWS STS tokens via GitHub OpenID Connect (`role-to-assume`).
- **🌐 HTTPS & Private Subnets:** Place ECS Fargate tasks in private subnets behind an **Application Load Balancer (ALB)** with **AWS Certificate Manager (ACM)** TLS termination, **AWS WAF**, and VPC Interface Endpoints for ECR/SSM/CloudWatch.
- **🔐 Out-of-Band Secret Management:** Mark the SSM parameter value with `lifecycle { ignore_changes = [value] }` or migrate to **AWS Secrets Manager** with automated rotation so Terraform state never holds secret values.
- **🗄️ Remote Terraform State:** Store `terraform.tfstate` in an encrypted **Amazon S3** bucket with native state locking rather than local disk.
- **📊 GitHub Security Tab (SARIF):** Upload Trivy IaC and image scan results as SARIF reports (`github/codeql-action/upload-sarif`) to centralize vulnerability tracking under the repository's **Security** tab (the workflow already declares `security-events: write`).
- **🧬 Supply-Chain Attestation:** Add SBOM generation (Syft/Trivy) and container image signing (**Sigstore Cosign**) prior to ECS deployment.

---

## 🧹 Teardown & Cleanup

To avoid ongoing AWS ECS Fargate charges after testing, destroy all provisioned resources cleanly with Terraform:

```bash
cd terraform
terraform destroy
```

> Because `force_delete = true` is configured on the ECR repository in [`terraform/main.tf`](terraform/main.tf), `terraform destroy` will automatically remove stored container images along with the repository, ECS cluster/service, IAM role, SSM parameter, Security Group, and CloudWatch log group.

---

<div align="center">

Built with security-first engineering by **[Gehan Liyanage](https://github.com/GehanLiyanage2002)**

</div>
