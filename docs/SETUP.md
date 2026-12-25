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
| **Bring-Your-Own Secrets (Vault / CyberArk / External Secrets)** | `existing_db_password_secret_id`, `existing_master_key_secret_id` |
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

  # Optional: Bring-your-own master key secret (from Vault / CyberArk / External Secrets)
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

---

## 7. Runtime Environment Variables Reference

You do **not** need to configure environment variables manually when deploying with this module — Cloud Run receives everything it needs automatically. This reference explains what the module injects, which secrets are mounted at boot, and why integration secrets are intentionally **not** environment variables.

### 7.1 Wired Automatically by This Module (Plain Values)

| Environment Variable | Set From | Purpose |
|---|---|---|
| `DATABASE_URL` | Cloud SQL instance (`private_network`, `enable_iam_db_auth`) | JDBC connection string for PostgreSQL 17 via Cloud SQL Connector (`ipTypes=PRIVATE` when Private IP is enabled) |
| `DATABASE_USER` | `enable_iam_db_auth` (`alertysense` or IAM service account) | Database user name |
| `ALERTYSENSE_WORK_DIR` | Fixed (`/tmp/alertysense/work`) | Ephemeral scratch directory inside the container |
| `ALERTYSENSE_AGENT_RUNNER` | Fixed (`cloud-run-job`) | Selects the Cloud Run v2 Job runner for isolated investigations |
| `ALERTYSENSE_AGENT_JOB` | `google_cloud_run_v2_job.agent` | Full resource ID of the ephemeral investigation agent job |
| `ALERTYSENSE_WORKSPACE_BUCKET` | `google_storage_bucket.workspaces` | Ephemeral GCS bucket for passing investigation context |
| `ALERTYSENSE_INBOX_ALERTS_SUB` | `google_pubsub_subscription.alerts` | Pull subscription for Cloud Monitoring alert notifications |
| `ALERTYSENSE_INBOX_ERRORS_SUB` | `google_pubsub_subscription.errors` | Pull subscription for Cloud Logging error streams |
| `ALERTYSENSE_MAX_INVESTIGATIONS` | `var.max_concurrent_investigations` (default `2`) | Maximum concurrent AI agent investigations |
| `ALERTYSENSE_IAP_AUDIENCE` | Host project number + Cloud Run service ID | Expected JWT audience for Google Cloud IAP verification |
| `ALERTYSENSE_GCP_PROJECT` | `var.project_id` | Host GCP project ID |
| `ALERTYSENSE_TEAM_NAME` | `var.team_name` | Team display name shown in the dashboard sidebar |
| `ALERTYSENSE_ENV` | `var.environment` | Environment badge (`staging`, `production`, etc.) |
| `ALERTYSENSE_INFRA_VERSION` | Module `local.infra_version` | Module version string for infra ↔ app compatibility reporting |

### 7.2 Core Secrets Mounted as Environment Variables (Only 2)

Only **two** bootstrap secrets are mounted into Cloud Run at startup because the application cannot boot without them:

| Environment Variable | BYO Terraform Variable | Purpose |
|---|---|---|
| `DATABASE_PASSWORD` | `existing_db_password_secret_id` | Cloud SQL password. **Not mounted** (set to empty string) when `enable_iam_db_auth = true`. |
| `ALERTYSENSE_MASTER_KEY` | `existing_master_key_secret_id` | 32-byte base64 AES-256-GCM key used to encrypt any settings stored in PostgreSQL. |

### 7.3 Why Integration Secrets Are NOT Environment Variables

Secrets for **GitHub (App `.pem` or PAT), Atlassian (Jira & Confluence), Slack, Email (SMTP), On-Call Paging, and AI Providers** do **not** need to be passed as environment variables:

1. **Zero startup blockers:** Cloud Run refuses to start a revision if a mounted secret has no version yet. Mounting optional integration secrets would force every team to populate every secret before first boot.
2. **Live rotation without restarts:** Secret Manager references (`sm://<secret-id>` or `projects/<project>/secrets/<id>/versions/latest`) configured in the UI are resolved on demand via Workload Identity with a 5-minute in-memory cache.
3. **Flexible adoption:** Teams can store integration secrets in Google Secret Manager (recommended — see [Section 4](#4-storing-integration-secrets-in-google-secret-manager-optional-recommended)) or paste them directly in the UI (AES-256-GCM encrypted at rest with `ALERTYSENSE_MASTER_KEY`).

### 7.4 Optional Runtime Environment Variables (Advanced / Non-Module Deployments)

When running the AlertySense container outside this module (for example in local Docker, GKE, or behind a custom OIDC proxy), the application also supports these optional variables:

| Category | Environment Variable | Default | Purpose |
|---|---|---|---|
| **Server & DB Pool** | `PORT` | `8080` | HTTP listen port |
| | `DATABASE_POOL_MAX` | `10` | Maximum HikariCP connection pool size |
| | `DATABASE_POOL_MIN_IDLE` | `2` | Minimum idle HikariCP connections |
| **Tuning & Retention** | `ALERTYSENSE_THRESHOLD_MIN` | `10` | Minimum error occurrences before triggering investigation |
| | `ALERTYSENSE_THRESHOLD_WINDOW` | `5m` | Sliding window for error threshold counting |
| | `ALERTYSENSE_RETENTION_DAYS` | `90` | Days to retain incident occurrence history |
| | `ALERTYSENSE_PUBLIC_URL` | `http://localhost:8080` | External dashboard URL used in links and notifications |
| | `ALERTYSENSE_OSV_URL` | `https://api.osv.dev` | OSV vulnerability API endpoint for security scans |
| | `ALERTYSENSE_LOCAL_SCAN_ROOT` | *(empty)* | Optional local repository root for offline/local scans |
| | `ALERTYSENSE_MOBILE_RELAY` | `wss://relay.alertysense.com` | Relay endpoint for optional mobile notifications |
| **Local / Docker** | `ALERTYSENSE_MASTER_KEY_FILE` | `~/.alertysense/master.key` | File path fallback when `ALERTYSENSE_MASTER_KEY` is unset |
| | `ALERTYSENSE_AGENT_ADC_FILE` | `~/.config/gcloud/application_default_credentials.json` | ADC credentials file mounted for local Docker agent runs |
| **Alternative Auth (Non-IAP)** | `ALERTYSENSE_OIDC_ISSUER` | *(empty)* | OIDC issuer URL (when not using Google Cloud IAP) |
| | `ALERTYSENSE_OIDC_AUDIENCE` | *(empty)* | Expected OIDC token audience |
| | `ALERTYSENSE_OIDC_JWKS_URL` | *(empty)* | Optional explicit OIDC JWKS endpoint |
| | `ALERTYSENSE_ALB_ARN` | *(empty)* | Load balancer ARN for ALB JWT verification |
| | `ALERTYSENSE_ALB_CLIENT_ID` | *(empty)* | Expected ALB OIDC client ID |
| **Optional GitHub Bootstrap** | `GITHUB_APP_PRIVATE_KEY_SECRET` | *(empty)* | Optional Secret Manager *reference path* (not the key content) to pre-fill the GitHub App Private Key field on first boot; unset by default because `sm://<secret-id>` can be entered directly in the UI |
| | `GITHUB_API_URL` | `https://api.github.com` | GitHub API base URL (GitHub Enterprise Server override) |
| | `GITHUB_TOKEN` | *(empty)* | Optional fallback token for manifest fetches (normally configured in the UI) |