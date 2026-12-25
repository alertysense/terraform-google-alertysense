# AlertySense on Google Cloud — Complete Setup Guide (Any Environment)

Deploy **AlertySense** into any GCP environment (evaluation, staging, or hardened enterprise landing zone) using [`alertysense/terraform-google-alertysense`](https://github.com/alertysense/terraform-google-alertysense).

> **Independent Versioning:** Terraform module versions (`v0.0.1`, `v0.0.2`, …) and container image versions (`app:0.0.14`, `agent:0.0.14`, …) are versioned separately. Routine app upgrades only bump `app_image` / `agent_image` with zero infrastructure changes.

---

## 1. Prerequisites (5 Minutes)

### Tools
- **Terraform** `>= 1.6.0` (or OpenTofu `>= 1.6`)
- **`gcloud` CLI** authenticated to your target GCP project (`gcloud auth application-default login`)

### Minimum IAM Roles for the Terraform Deployer
Grant the principal running `terraform apply` (your CI service account or platform engineer) these roles on the **host GCP project**:

| Role | Why It Is Needed |
|---|---|
| `roles/run.admin` | Create Cloud Run app service and agent v2 Job |
| `roles/cloudsql.admin` | Create Cloud SQL PostgreSQL 17 instance, DB, and user |
| `roles/secretmanager.admin` | Create/bind core Secret Manager secrets (`db_password`, `master_key`) |
| `roles/pubsub.admin` | Create pull-only alerts, errors, and dead-letter topics/subscriptions |
| `roles/logging.configWriter` | Create Log Router error sinks in watched projects |
| `roles/monitoring.admin` | Create Pub/Sub notification channel, metrics scopes, and self-monitoring alerts |
| `roles/storage.admin` | Create ephemeral GCS workspace bucket |
| `roles/iam.serviceAccountAdmin` | Create least-privilege `alertysense` and `alertysense-agent` service accounts |
| `roles/resourcemanager.projectIamAdmin` | Bind read-only viewer roles and IAP group access |
| `roles/iap.admin` | Enable IAP access for your dashboard Google Group |

*(On any **additional watched projects**, the deployer only needs `roles/logging.configWriter`, `roles/resourcemanager.projectIamAdmin`, and optionally `roles/monitoring.metricsScopesAdmin`.)*

### Dashboard Access & Container Image Pull Access
1. **Google Group:** Pick (or create) a Google Group for engineers who may open the dashboard (e.g. `group:platform-team@company.com`). Individual users and `allUsers` are intentionally disallowed.
2. **Image Pull Access:**
   - Find your host project number:
     ```bash
     gcloud projects describe <YOUR_HOST_PROJECT_ID> --format="value(projectNumber)"
     ```
   - Send that project number to AlertySense so your Cloud Run Service Agent (`service-<PROJECT_NUMBER>@serverless-robot-prod.iam.gserviceaccount.com`) is granted `roles/artifactregistry.reader` on the central registry — **or** mirror `app` and `agent` into your own private Artifact Registry and pass your mirrored image URLs.

---

## 2. Choose Your Environment Configuration

| Scenario | Recommended Settings |
|---|---|
| **Quickstart / Evaluation / Staging** | Defaults (auto-generated secrets, connector-only Cloud SQL, `high_availability = false`) |
| **Hardened Enterprise Production** | `high_availability = true`, `enable_iam_db_auth = true`, `private_network` + `vpc_connector`, `kms_key_name` (CMEK) |
| **Bring-Your-Own Secrets (Vault / CyberArk / Kiya)** | `existing_db_password_secret_id`, `existing_master_key_secret_id` |
| **Landing Zone Manages APIs & Registry Centrally** | `enable_apis = false`, `create_artifact_registry = false` |
| **Multi-Team / Separate Project Ownership** | Use `watched_projects = [...]`, or drop `modules/watched-project` into each team's own Terraform repo, or set `log_sink_folder_id` |
| **Corporate Load Balancer / Cloud Armor** | `ingress = "internal-and-cloud-load-balancing"` |

### Option A — Quickstart / Staging (`main.tf`)
```hcl
terraform {
  required_version = ">= 1.6.0"
  required_providers {
    google      = { source = "hashicorp/google", version = ">= 5.40.0, < 7.0.0" }
    google-beta = { source = "hashicorp/google-beta", version = ">= 5.40.0, < 7.0.0" }
  }
}

provider "google" {
  project = var.project_id
  region  = "europe-west1"
}

provider "google-beta" {
  project = var.project_id
  region  = "europe-west1"
}

module "alertysense" {
  source = "git::https://github.com/alertysense/terraform-google-alertysense.git?ref=v0.0.1"

  project_id       = "my-team-staging"
  region           = "europe-west1"
  team_name        = "Platform Engineering"
  environment      = "staging"

  app_image        = "europe-west1-docker.pkg.dev/alertysense/alertysense/app:0.0.14"
  agent_image      = "europe-west1-docker.pkg.dev/alertysense/alertysense/agent:0.0.14"

  iap_members      = ["group:platform-team@example.com"]
  operator_members = ["group:platform-team@example.com"]
  watched_projects = ["my-team-staging", "my-team-prod"]
}

output "dashboard_url" {
  value = module.alertysense.dashboard_url
}
```

### Option B — Hardened Enterprise Production (Private IP Cloud SQL, Passwordless IAM DB Auth, HA, CMEK, BYO Secrets)
```hcl
module "alertysense" {
  source = "git::https://github.com/alertysense/terraform-google-alertysense.git?ref=v0.0.1"

  project_id               = "enterprise-ops-prod"
  region                   = "europe-west1"
  team_name                = "Core Reliability"
  environment              = "production"
  enable_apis              = false # Managed by landing zone
  create_artifact_registry = false

  app_image   = "europe-west1-docker.pkg.dev/alertysense/alertysense/app:0.0.14"
  agent_image = "europe-west1-docker.pkg.dev/alertysense/alertysense/agent:0.0.14"

  iap_members      = ["group:sre-team@company.com"]
  operator_members = ["group:sre-team@company.com"]
  watched_projects = ["enterprise-ops-prod", "payments-prod", "orders-prod"]

  # Private-IP-only Cloud SQL (zero public IP) + Passwordless IAM DB Auth + HA + CMEK
  high_availability           = true
  enable_iam_db_auth          = true
  private_network             = "projects/shared-vpc-host/global/networks/prod-vpc"
  vpc_connector               = "projects/enterprise-ops-prod/locations/europe-west1/connectors/alertysense-vpc"
  vpc_egress                  = "private-ranges-only" # or "all-traffic" for strict egress NAT/firewalls
  ingress                     = "internal-and-cloud-load-balancing"
  kms_key_name                = "projects/enterprise-kms/locations/europe-west1/keyRings/ops/cryptoKeys/alertysense"
  db_tier                     = "db-custom-2-7680"
  db_disk_autoresize_limit_gb = 100
  deletion_protection         = true

  # Optional: Bring-your-own master key secret (from Vault / CyberArk / Kiya)
  existing_master_key_secret_id = "alertysense-master-key"
}
```

### Option C — Cross-Team Self-Service Workload Onboarding (`modules/watched-project`)
When another team owns its own GCP project and Terraform repository, they add this 5-line submodule to their own repo:
```hcl
module "alertysense_watch" {
  source                            = "git::https://github.com/alertysense/terraform-google-alertysense.git//modules/watched-project?ref=v0.0.1"
  project_id                        = "payments-prod"
  alertysense_service_account_email = "alertysense@enterprise-ops-prod.iam.gserviceaccount.com"
  errors_topic_id                   = "projects/enterprise-ops-prod/topics/alertysense-errors-topic"
}
```

---

## 3. Deploy & First Sign-In (3 Steps)

1. **Apply Terraform:**
   ```bash
   terraform init
   terraform plan
   terraform apply
   ```
   *(If your images are not yet mirrored/available, apply once with `deploy_app = false` to provision the project, IAM, DB, and Pub/Sub, then flip `deploy_app = true`.)*
2. **Open the Dashboard:**
   Copy the `dashboard_url` Terraform output into your browser and sign in with a Google account belonging to your `iap_members` group.
3. **Complete In-App Setup (`#/integrations`):**
   - **Google Cloud:** Click **Test connection** (Workload Identity is pre-wired).
   - **GitHub:** Connect a GitHub App (recommended) or fine-grained PAT.
   - **AI Model:** Configure Vertex AI (Gemini via Workload Identity — zero keys), OpenAI/Codex, Anthropic, or your internal AI Gateway.
   - **Services (`#/services`):** Discover Cloud Run / GKE services or bulk-import via CSV (set optional **Domain** to group sibling services).
   - **Optional:** Connect **Atlassian (Jira & Confluence)**, **Slack**, **Email**, and **On-Call Escalation**.

---

## 4. Storing Integration Secrets in Google Secret Manager (Optional, Recommended)

Organizations create and own whichever integration secrets they actually use (GitHub, Atlassian, Slack, SMTP, Paging, AI). **Zero secret values need to be stored in Postgres or Terraform state.**

1. Create a secret in your host GCP project and grant `roles/secretmanager.secretAccessor` **only** to the `alertysense` app service account (never to `alertysense-agent`):
   ```bash
   gcloud secrets create alertysense-slack-bot-token --project=<PROJECT_ID> --replication-policy=automatic
   printf '%s' 'xoxb-...' | gcloud secrets versions add alertysense-slack-bot-token --project=<PROJECT_ID> --data-file=-

   gcloud secrets add-iam-policy-binding alertysense-slack-bot-token \
     --project=<PROJECT_ID> \
     --member="serviceAccount:alertysense@<PROJECT_ID>.iam.gserviceaccount.com" \
     --role="roles/secretmanager.secretAccessor"
   ```
   *(Or list your created secret IDs in `existing_integration_secret_ids = { slack_bot_token = "alertysense-slack-bot-token" }` so Terraform binds `secretAccessor` automatically.)*
2. Open **AlertySense → Integrations → Secret Manager** (`#/integrations/secrets`) to scan all secrets visible in your project and copy any reference path.
3. Paste `sm://<secret-id>` (or `projects/<project>/secrets/<secret-id>/versions/latest`) into the secret field of any integration:

| Integration | Secret Field(s) | Recommended Secret ID |
|---|---|---|
| **GitHub App** | Private Key (`.pem`) | `alertysense-github-app-private-key` |
| **GitHub PAT** | Personal Access Token | `alertysense-github-token` |
| **Atlassian Service Account** | Client Secret | `alertysense-atlassian-client-secret` |
| **Atlassian API Token** | API Token | `alertysense-atlassian-api-token` |
| **Slack App** | Bot User OAuth Token | `alertysense-slack-bot-token` |
| **Slack Webhook** | Webhook URL | `alertysense-slack-webhook-url` |
| **Email (SMTP)** | Password | `alertysense-smtp-password` |
| **On-Call Paging / Twilio** | API Secret / Auth Token | `alertysense-paging-api-key` |
| **AI Provider** | API Key | `alertysense-ai-api-key` |

---

## 5. Safe Upgrades (App vs Terraform Module)

### Upgrading the App (Most Releases)
Change only `app_image` and `agent_image` (e.g. `0.0.14` → `0.0.15`) and run `terraform apply`. Flyway applies database migrations automatically on startup with zero infrastructure churn.

### Upgrading the Terraform Module
Bump `?ref=v0.0.1` → `?ref=v0.0.2`, review `terraform plan` (confirm zero destroys of stateful resources like Cloud SQL, GCS, or Secrets), and apply.

### Automated Upgrade PRs (Renovate)
Add a `renovate.json` to your infrastructure repo to receive automatic PRs whenever a new module tag is released:
```json
{
  "$schema": "https://docs.renovatebot.com/renovate-schema.json",
  "extends": ["config:recommended"],
  "terraform": { "enabled": true }
}
```

---

## 6. Verification & Troubleshooting

### Quick Health Checklist
- [ ] Dashboard loads via IAP and shows your team name & environment in the sidebar.
- [ ] **Intake** (`#/intake`) shows **Real-time intake active**.
- [ ] **Integrations → Google Cloud** test passes (`✓ Authenticated as alertysense@...`).
- [ ] Triggering a test `ERROR` log in a watched Cloud Run/GKE workload opens an incident and launches the `alertysense-agent` Cloud Run Job.

### Common Errors & Fixes
| Symptom | Cause & Fix |
|---|---|
| **IAP 403 Forbidden** | Your Google account is not a member of any group in `iap_members`. Add yourself to the Google Group and wait ~2 min for propagation. |
| **Cloud Run fails pulling image (`403` / `404`)** | Grant `roles/artifactregistry.reader` to `service-<PROJECT_NUMBER>@serverless-robot-prod.iam.gserviceaccount.com` on the image registry. |
| **Secret Manager `403` in AlertySense** | Bind `roles/secretmanager.secretAccessor` for `alertysense@<PROJECT_ID>.iam.gserviceaccount.com` on that specific secret (or add it to `existing_integration_secret_ids`). |
| **Private IP Cloud SQL connection timeout** | Ensure `vpc_connector` is in the same region and VPC as `private_network`, Private Services Access peering is active, and `vpc_egress = "private-ranges-only"`. |
| **Atlassian `401: scope does not match`** | Add Jira (`read:jira-work`, `write:jira-work`, `read:jira-user`) and Confluence (`read:space:confluence`, `read:page:confluence`, `write:page:confluence`) scopes in `admin.atlassian.com → Service accounts`. |

### Clean Teardown / Uninstall
Before running `terraform destroy` on an evaluation environment, set `deletion_protection = false` and apply once so Cloud SQL can be destroyed cleanly.