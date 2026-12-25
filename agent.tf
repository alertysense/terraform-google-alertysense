# Ephemeral non-root AI investigation sandbox: private GCS workspace bucket (1-day auto-delete) + Cloud Run v2 Job.

#trivy:ignore:GCP-0078 Versioning disabled intentionally: ephemeral workspace archives hold source clones and expire after 1 day.
#trivy:ignore:GCP-0077 Data access is audited via Cloud Audit Logs rather than separate bucket access-log storage.
resource "google_storage_bucket" "workspaces" {
  name                        = "${var.project_id}-${local.name}-workspaces"
  project                     = var.project_id
  location                    = upper(var.region)
  labels                      = local.labels
  uniform_bucket_level_access = true
  public_access_prevention    = "enforced"
  force_destroy               = true

  dynamic "encryption" {
    for_each = var.kms_key_name == null ? [] : [var.kms_key_name]
    content {
      default_kms_key_name = encryption.value
    }
  }

  lifecycle_rule {
    condition {
      age = 1
    }
    action {
      type = "Delete"
    }
  }
}

resource "google_storage_bucket_iam_member" "workspaces" {
  for_each = {
    app   = google_service_account.app.email
    agent = google_service_account.agent.email
  }
  bucket = google_storage_bucket.workspaces.name
  role   = "roles/storage.objectAdmin"
  member = "serviceAccount:${each.value}"
}

resource "google_cloud_run_v2_job" "agent" {
  count    = local.app_count
  name     = "${local.name}-agent"
  project  = var.project_id
  location = var.region
  labels   = local.labels

  template {
    task_count = 1
    template {
      service_account = google_service_account.agent.email
      timeout         = "1800s"
      max_retries     = 0

      containers {
        image = var.agent_image
        resources {
          limits = {
            cpu    = "2"
            memory = "4Gi"
          }
        }
        env {
          name  = "ALERTYSENSE_WORKSPACE_BUCKET"
          value = google_storage_bucket.workspaces.name
        }
        env {
          name  = "GOOGLE_CLOUD_PROJECT"
          value = var.project_id
        }
        env {
          name  = "GOOGLE_VERTEX_LOCATION"
          value = var.vertex_location
        }
      }
    }
  }

  lifecycle {
    ignore_changes = [launch_stage]
  }

  depends_on = [google_project_service.required]
}

resource "google_cloud_run_v2_job_iam_member" "app_runs_agent" {
  count    = local.app_count
  project  = var.project_id
  location = var.region
  name     = google_cloud_run_v2_job.agent[0].name
  role     = "roles/run.developer"
  member   = "serviceAccount:${google_service_account.app.email}"
}
