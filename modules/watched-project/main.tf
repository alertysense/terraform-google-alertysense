# Connects a separately owned GCP workload project to an existing AlertySense deployment
# using strictly read-only viewer IAM and a Cloud Logging sink into AlertySense's Pub/Sub errors topic.

locals {
  viewer_roles = toset([
    "roles/logging.viewer",
    "roles/monitoring.viewer",
    "roles/run.viewer",
    "roles/container.viewer",
  ])

  error_filter = join(" AND ", [
    "severity >= ERROR",
    "(resource.type=\"cloud_run_revision\" OR resource.type=\"cloud_run_job\" OR resource.type=\"k8s_container\")",
  ])
}

resource "google_project_iam_member" "viewer" {
  for_each = local.viewer_roles
  project  = var.project_id
  role     = each.value
  member   = "serviceAccount:${var.alertysense_service_account_email}"
}

resource "google_logging_project_sink" "errors" {
  name                   = var.sink_name
  project                = var.project_id
  destination            = "pubsub.googleapis.com/${var.errors_topic_id}"
  filter                 = local.error_filter
  description            = "AlertySense: streams ERROR+ logs from Cloud Run and GKE workloads"
  unique_writer_identity = true
}
