# Native Identity-Aware Proxy directly in front of Cloud Run (restricted strictly to var.iap_members).

resource "google_project_service_identity" "iap" {
  count    = local.app_count
  provider = google-beta
  project  = var.project_id
  service  = "iap.googleapis.com"

  depends_on = [google_project_service.required]
}

resource "google_cloud_run_service_iam_member" "iap_invoker" {
  count    = local.app_count
  project  = var.project_id
  location = var.region
  service  = google_cloud_run_service.app[0].name
  role     = "roles/run.invoker"
  member   = "serviceAccount:${google_project_service_identity.iap[0].email}"
}

resource "google_iap_web_iam_member" "dashboard" {
  for_each = var.deploy_app ? toset(var.iap_members) : toset([])
  project  = var.project_id
  role     = "roles/iap.httpsResourceAccessor"
  member   = each.value

  condition {
    title       = "${local.name}-dashboard-only"
    description = "Restrict IAP access strictly to the ${local.name} Cloud Run service in ${var.region}"
    expression  = join(" || ", [for host in local.dashboard_hosts : "request.host == \"${host}\""])
  }
}

locals {
  iap_audience = "/projects/${data.google_project.host.number}/locations/${var.region}/services/${local.name}"

  dashboard_hosts = var.deploy_app ? distinct([
    "${local.name}-${data.google_project.host.number}.${var.region}.run.app",
    trimprefix(google_cloud_run_service.app[0].status[0].url, "https://"),
  ]) : []
}
