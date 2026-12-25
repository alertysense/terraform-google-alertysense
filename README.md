# AlertySense Terraform Module for Google Cloud (`terraform-google-alertysense`)

Production-ready, zero-dependency Terraform module for deploying **AlertySense** into any Google Cloud environment.

- **Full Setup Guide (all environments & enterprise hardening):** **[`docs/SETUP.md`](docs/SETUP.md)**
- **Runtime Environment Variables Reference:** **[`docs/SETUP.md#7-runtime-environment-variables-reference`](docs/SETUP.md#7-runtime-environment-variables-reference)**
- **Examples:** [`examples/quickstart/`](examples/quickstart/) · [`examples/enterprise-ha/`](examples/enterprise-ha/)
- **Cross-Team Submodule:** [`modules/watched-project/`](modules/watched-project/)

## Quickstart

```hcl
module "alertysense" {
  source = "git::https://github.com/alertysense/terraform-google-alertysense.git?ref=v0.0.1"

  project_id       = "my-gcp-project"
  region           = "europe-west1"
  team_name        = "Platform Engineering"
  environment      = "production"

  app_image        = "europe-west1-docker.pkg.dev/alertysense/alertysense/app:<APP_VERSION>"
  agent_image      = "europe-west1-docker.pkg.dev/alertysense/alertysense/agent:<AGENT_VERSION>"

  iap_members      = ["group:platform-team@example.com"]
  watched_projects = ["my-gcp-project", "my-prod-workloads"]
}
```

## Module ↔ App Compatibility Matrix

Terraform module versions and container image versions are released independently so routine app updates never require infrastructure changes:

| Terraform Module | Supported App / Agent Versions | Highlights |
|---|---|---|
| `v0.0.1` | `>= 0.0.12` | Cloud Run + IAP, ephemeral Agent v2 Job, Cloud SQL Postgres 17 (Private IP / IAM DB Auth / HA / CMEK), Pub/Sub pull inbox, Log Router sinks, Cloud Monitoring policies, Secret Manager viewer/accessor support |
| `v0.0.2` | `>= 0.0.12` | Complete `docs/SETUP.md` guide, synced `ALERTYSENSE_INFRA_VERSION`, CI tag-version guard |

## Enterprise Capabilities Built In
- **Zero static cloud keys** (Workload Identity everywhere)
- **Private-IP-only Cloud SQL** (`private_network` + `vpc_connector` + automatic `ipTypes=PRIVATE`)
- **Passwordless Cloud SQL IAM DB Auth** (`enable_iam_db_auth = true`)
- **Regional HA + PITR + CMEK** (`high_availability = true`, `kms_key_name`)
- **Customer-Owned Secret Manager Secrets** (`existing_db_password_secret_id`, `existing_master_key_secret_id`, `existing_integration_secret_ids`)
- **Isolated Non-Root Agent Sandbox** (`USER 10001`, separate zero-privilege SA with zero DB/Secret/Pub/Sub/Git access)
- **Strict IAP Access Control** (Google Groups only; optional `ingress = "internal-and-cloud-load-balancing"` for Cloud Armor / corporate LB)