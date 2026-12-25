# Read-only viewer IAM across watched projects for log collection, service discovery, and live log streaming.

resource "google_project_iam_member" "watched" {
  for_each = local.watched_grants
  project  = each.value.project
  role     = each.value.role
  member   = "serviceAccount:${google_service_account.app.email}"
}

resource "google_monitoring_monitored_project" "watched" {
  for_each      = var.configure_metrics_scope ? local.other_watched : toset([])
  metrics_scope = "locations/global/metricsScopes/${var.project_id}"
  name          = each.key
}
