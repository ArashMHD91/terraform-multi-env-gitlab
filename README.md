# 🌍 Multi-Environment Terraform Deployment with GitLab CI/CD

A real-world Infrastructure as Code project that provisions isolated AWS environments (`develop` and `main/prod`) using **Terraform Workspaces**, with a fully automated **GitLab CI/CD pipeline** handling validate → plan → apply stages per branch.

---

## 📐 Architecture Overview

```
GitLab Repository
├── develop branch  ──►  GitLab CI  ──►  terraform workspace: develop  ──►  AWS (web-server-develop)
└── main branch     ──►  GitLab CI  ──►  terraform workspace: main      ──►  AWS (web-server-main)

AWS Backend
├── S3 Bucket         ──►  Remote state storage (per workspace)
└── DynamoDB Table    ──►  State locking (prevents concurrent applies)
```

**Stack:** Terraform · AWS (EC2, S3, DynamoDB, IAM) · GitLab CI/CD

---

## 📁 Project Structure

```
terraform-multi-env-gitlab/
├── main.tf               # EC2 instance + Security Group resources
├── variables.tf          # Input variable declarations
├── outputs.tf            # Output values (instance ID, IP, environment)
├── backend.tf            # S3 remote backend + state locking config
├── terraform.tfvars      # Default local variable values (gitignored)
├── .gitlab-ci.yml        # GitLab CI/CD pipeline definition
└── .gitignore            # Excludes state files and sensitive data
```

---

## 📄 File Explanations

### `main.tf`
The core infrastructure file. Defines two AWS resources:
- **`aws_security_group`** — opens ports 22 (SSH) and 80 (HTTP), with full egress. Named dynamically as `web-sg-<environment>` so each workspace gets its own isolated security group.
- **`aws_instance`** — an EC2 instance tagged `web-server-<environment>`, using the instance type passed in as a variable. The `${var.environment}` interpolation ensures dev and prod resources never conflict in AWS.

### `variables.tf`
Declares three input variables:
- `aws_region` — defaults to `eu-central-1`
- `environment` — receives its value from the CI pipeline at runtime (`develop` or `main`)
- `instance_type` — passed in via `-var` flag in the pipeline, allowing different sizes per environment

### `outputs.tf`
Exposes three values after `terraform apply`:
- `instance_id` — the AWS resource ID of the created EC2 instance
- `instance_public_ip` — the public IP address for SSH/HTTP access
- `environment` — confirms which workspace/environment was deployed

### `backend.tf`
Configures Terraform to store state remotely instead of locally:
- **S3 bucket** — holds the `.tfstate` file. Terraform Workspaces automatically organizes these under `env:/<workspace>/` prefix, so `develop` and `main` states are fully isolated.
- **`use_lockfile = true`** — enables native S3 state locking (Terraform 1.10+), preventing two pipeline jobs from corrupting state by writing simultaneously.
- **`encrypt = true`** — enables server-side encryption on the state file, which may contain sensitive resource metadata.

### `terraform.tfvars`
Default variable values used for **local development only**. This file is gitignored and never pushed to the repository. In the CI pipeline, variables are injected directly via `-var` flags, so this file is not needed there.

### `.gitlab-ci.yml`
The pipeline definition. Three stages run on every push to `develop` or `main`:

1. **validate** — runs `terraform validate` to catch syntax and config errors early
2. **plan** — selects (or creates) the workspace matching the branch name, then runs `terraform plan` to preview changes
3. **apply** — runs `terraform apply`:
   - On `main`: **automatic** — infrastructure is applied immediately
   - On `develop`: **manual** — a human must click the ▶️ button in GitLab to approve

Key design decisions:
- `CI_ENVIRONMENT: $CI_COMMIT_REF_NAME` maps the branch name to the Terraform workspace name
- The variable is intentionally **not** named `TF_WORKSPACE` — that is a reserved Terraform environment variable that overrides workspace selection and causes conflicts
- AWS credentials (`AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_DEFAULT_REGION`) are stored as **masked, unprotected** CI/CD variables in GitLab settings — never hardcoded

### `.gitignore`
Excludes files that must not be committed:
- `.terraform/` — local provider cache, large and machine-specific
- `terraform.tfstate` and backups — state must live in S3, not in git
- `terraform.tfvars` — may contain sensitive local values
- `*.tfplan` — plan output files

---

## 🚀 How to Reproduce This Project

### Prerequisites
- AWS account with programmatic access (IAM user with EC2, S3, DynamoDB permissions)
- GitLab account (free tier is sufficient)
- Terraform installed locally (v1.10+ recommended)
- Git Bash or any terminal

---

### Step 1 — Create AWS Backend Resources

**S3 Bucket** (AWS Console → S3 → Create bucket):
- Region: `eu-central-1`
- Enable versioning ✅
- Block all public access ✅

**DynamoDB Table** (AWS Console → DynamoDB → Create table):
- Table name: `terraform-state-lock`
- Partition key: `LockID` (String)
- Capacity mode: On-demand

**IAM User** (AWS Console → IAM → Users → Create user):
- Name: `gitlab-ci-terraform`
- Attach policies: `AmazonEC2FullAccess`, `AmazonS3FullAccess`, `AmazonDynamoDBFullAccess`
- Create access key → save the Key ID and Secret

---

### Step 2 — Set Up GitLab Repository

1. Create a new blank project on GitLab (public, initialize with README)
2. Clone it locally:
```bash
git clone https://gitlab.com/<your-username>/terraform-multi-env-gitlab.git
cd terraform-multi-env-gitlab
```
3. Create the `develop` branch:
```bash
git checkout -b develop
git push origin develop
```

---

### Step 3 — Add GitLab CI/CD Variables

Go to **GitLab → Settings → CI/CD → Variables → Expand** and add:

| Key | Value | Masked | Protected |
|---|---|---|---|
| `AWS_ACCESS_KEY_ID` | your key ID | ✅ | ❌ |
| `AWS_SECRET_ACCESS_KEY` | your secret | ✅ | ❌ |
| `AWS_DEFAULT_REGION` | `eu-central-1` | ❌ | ❌ |

> ⚠️ Make sure **Protected is OFF** — otherwise variables won't be injected into pipelines running on unprotected branches like `develop`.

---

### Step 4 — Clone This Repo's Files

Clone this repository and copy all `.tf` files and `.gitlab-ci.yml` into your GitLab project:

```bash
git clone https://github.com/ArashMHD91/terraform-multi-env-gitlab.git
```

Then update `backend.tf` with your own S3 bucket name:

```hcl
terraform {
  backend "s3" {
    bucket       = "your-bucket-name-here"
    key          = "multi-env/terraform.tfstate"
    region       = "eu-central-1"
    use_lockfile = true
    encrypt      = true
  }
}
```

---

### Step 5 — Push and Trigger the Pipeline

Push to `develop` to trigger the staging pipeline:
```bash
git add .
git commit -m "feat: add terraform multi-env infrastructure"
git push origin develop
```

Go to **GitLab → CI/CD → Pipelines** and watch the three stages run. When `apply` appears with a ▶️ button, click it to approve the staging deployment.

Then merge to `main` to trigger the prod pipeline (apply runs automatically):
```bash
git checkout main
git merge develop
git push origin main
```

---

### Step 6 — Verify in AWS

After both pipelines complete, verify in AWS Console:
- **EC2 → Instances**: `web-server-develop` and `web-server-main` running
- **S3 → your bucket**: state files at `env:/develop/multi-env/terraform.tfstate` and `env:/main/multi-env/terraform.tfstate`

---

### Step 7 — Cleanup (Important — avoid costs!)

```bash
terraform init
terraform workspace select develop
terraform destroy -var="environment=develop" -var="instance_type=t3.micro" -auto-approve

terraform workspace select main
terraform destroy -var="environment=main" -var="instance_type=t3.micro" -auto-approve
```

Then manually delete from AWS Console:
- S3 bucket (empty it first, then delete)
- DynamoDB table
- IAM user and access key

---

## 💡 Key Concepts Demonstrated

- **Terraform Workspaces** — isolated state per environment from a single codebase
- **Remote Backend (S3)** — shared, versioned state storage safe for team use
- **State Locking** — prevents concurrent pipeline runs from corrupting infrastructure state
- **GitLab CI/CD** — automated pipeline with branch-based environment targeting
- **Manual approval gate** — human-in-the-loop for staging, automated for prod
- **Masked CI variables** — secrets never appear in pipeline logs

---

## 👤 Author

**Arash Mohammadi** — Junior DevOps & Cloud Engineer  
🔗 [GitHub](https://github.com/ArashMHD91) · [LinkedIn](https://linkedin.com/in/arash-mohammadi)