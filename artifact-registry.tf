resource "google_artifact_registry_repository" "images" {
  count         = var.create_artifact_registry ? 1 : 0
  project       = var.project_id
  location      = var.region
  repository_id = local.name
  format        = "DOCKER"
  description   = "Private container images for AlertySense app and non-root AI agent sandbox."
  labels        = local.labels
  kms_key_name  = var.kms_key_name

  cleanup_policies {
    id     = "keep-recent-versions"
    action = "KEEP"
    most_recent_versions {
      keep_count = 15
    }
  }

  depends_on = [google_project_service.required]
}
