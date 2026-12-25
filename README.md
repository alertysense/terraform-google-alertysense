# AlertySense Terraform Module for Google Cloud (`terraform-google-alertysense`)

Production-ready, zero-dependency Terraform module for deploying **AlertySense** into your Google Cloud project:

- **Cloud Run Service** behind native **Google Identity-Aware Proxy (IAP)** (restricted strictly to Google Groups / authorized IAM principals — never `allUsers`).
- **Ephemeral Non-Root Cloud Run v2 Agent Job** (`alertysense-agent`) with an isolated service account (zero DB, Secret Manager, Pub/Sub, or Git credentials).
- **Cloud SQL PostgreSQL 17** with enforced SSL (`ENCRYPTED_ONLY`), PITR backups, audit logging flags, 50 GB disk auto-resize cap, optional HA (`REGIONAL`), optional Private IP, optional CMEK, and optional passwordless IAM DB auth.
- **Pull-Only Pub/Sub Inbox** (separate alerts, errors, and dead-letter topics) + **Log Router error sinks** across watched GCP projects.
- **Cloud Monitoring** Pub/Sub notification channel, optional per-service alert policies, and self-monitoring health alerts.
- **Workload Identity Everywhere** — zero static cloud JSON keys.

## Quickstart

```hcl
module "alertysense" {
  source = "git::https://github.com/berat-kramp/terraform-google-alertysense.git?ref=v0.0.14"

  project_id       = "my-gcp-project"
  region           = "europe-west1"
  team_name        = "Platform Engineering"
  environment      = "production"
  app_image        = "europe-west1-docker.pkg.dev/alertysense/alertysense/app:0.0.13"
  agent_image      = "europe-west1-docker.pkg.dev/alertysense/alertysense/agent:0.0.13"
  iap_members      = ["group:platform-team@example.com"]
  watched_projects = ["my-gcp-project", "my-prod-workloads"]
}
```

See `examples/quickstart/` and `examples/enterprise-ha/` for full configurations (including BYO Secret Manager secrets, GitHub App private key secret shells, HA Cloud SQL, Private IP, and CMEK).

## Versioning & Upgrades
- Pin a release tag (`?ref=vX.Y.Z`) and upgrade via normal Terraform PRs (compatible with Renovate & Dependabot).
- Every release sets `ALERTYSENSE_INFRA_VERSION` on Cloud Run so the AlertySense dashboard can verify compatibility.
- Stateful resources (`google_sql_database_instance`, `google_storage_bucket`, Secret Manager secrets) follow additive-only evolution.
# terraform-google-alertysense
