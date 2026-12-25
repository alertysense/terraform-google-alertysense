# Changelog

## v0.0.18
- Removed module-created integration secret shells (including GitHub App key shell): organizations create and own their own integration secrets in Secret Manager and optionally grant access via `existing_integration_secret_ids`.

## v0.0.17
- Added `create_integration_secret_shells` & `existing_integration_secret_ids` to provision Secret Manager shells for GitHub, Atlassian, Slack, SMTP, Paging, and AI secrets with least-privilege `secretAccessor` grants to the app SA only.
- Granted read-only `roles/secretmanager.viewer` (metadata-only, no payload access) to the app SA so AlertySense's in-app Secret Manager scanner can discover project secrets.

## v0.0.16
- Full Private-IP-only Cloud SQL support (`ipv4_enabled = false`, `enable_private_path_for_google_cloud_services = true`, automatic `ipTypes=PRIVATE` in JDBC URL, and `run.googleapis.com/vpc-access-egress` annotation via `var.vpc_egress`).
- Added configurable Cloud Run `var.ingress` (`all`, `internal-and-cloud-load-balancing`, `internal`) for enterprises fronting AlertySense with Cloud Armor or corporate Load Balancers.

## v0.0.15
- Renamed optional auto-created secret resources to `managed_*` for clean zero-downtime `moved {}` migrations from BYO Secret Manager workflows.

## v0.0.14
- Initial standalone Terraform module release for Google Cloud (`terraform-google-alertysense`).
- Includes Cloud Run + IAP, ephemeral Cloud Run v2 Agent Job, Cloud SQL Postgres 17 (optional HA, Private IP, CMEK, IAM DB auth), Pub/Sub pull inbox + DLQ, Log Router sinks, Cloud Monitoring notification channel & optional per-service alert policies, self-monitoring alerts, BYO Secret Manager + GitHub App private key secret support, and `ALERTYSENSE_INFRA_VERSION` injection.
- Includes `modules/watched-project`, `examples/quickstart`, `examples/enterprise-ha`, and `bootstrap-github-wif`.
