# Dedicated least-privilege service accounts (zero static JSON keys; Workload Identity everywhere).

resource "google_service_account" "app" {
  project      = var.project_id
  account_id   = local.name
  display_name = "AlertySense application service account"
}

resource "google_project_iam_member" "app_host_roles" {
  for_each = toset(concat([
    "roles/aiplatform.user",
    "roles/cloudsql.client",
    "roles/cloudtrace.agent",
    "roles/secretmanager.viewer",
  ], var.enable_iam_db_auth ? ["roles/cloudsql.instanceUser"] : []))
  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.app.email}"
}

# Strictly isolated sandbox identity for the AI agent Cloud Run Job:
# ONLY Vertex AI inference and its ephemeral GCS workspace bucket — never DB, Secret Manager, Pub/Sub, or VCS keys.
resource "google_service_account" "agent" {
  project      = var.project_id
  account_id   = "${local.name}-agent"
  display_name = "AlertySense AI agent sandbox service account"
}

resource "google_project_iam_member" "agent_ai" {
  project = var.project_id
  role    = "roles/aiplatform.user"
  member  = "serviceAccount:${google_service_account.agent.email}"
}
