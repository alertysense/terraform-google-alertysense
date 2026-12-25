# Always-on Cloud Run service with native IAP, HTTP readiness/liveness probes, Secret Manager mounts, and Cloud SQL connector.
resource "google_cloud_run_service" "app" {
  count                      = local.app_count
  name                       = local.name
  project                    = var.project_id
  location                   = var.region
  autogenerate_revision_name = true

  metadata {
    namespace = var.project_id
    labels    = local.labels
    annotations = {
      "run.googleapis.com/ingress"     = var.ingress
      "run.googleapis.com/iap-enabled" = "true"
    }
  }

  template {
    metadata {
      labels = local.labels
      annotations = merge({
        "run.googleapis.com/execution-environment" = "gen2"
        "run.googleapis.com/cpu-throttling"        = "false"
        "run.googleapis.com/cloudsql-instances"    = local.db_connection_name
        "autoscaling.knative.dev/minScale"         = "1"
        "autoscaling.knative.dev/maxScale"         = tostring(var.max_instances)
        }, var.vpc_connector == "" ? {} : {
        "run.googleapis.com/vpc-access-connector" = var.vpc_connector
        "run.googleapis.com/vpc-access-egress"    = var.vpc_egress
      })
    }

    spec {
      service_account_name = google_service_account.app.email

      containers {
        image = var.app_image

        ports {
          name           = "http1"
          container_port = 8080
        }

        resources {
          limits = {
            cpu    = "2000m"
            memory = "2048Mi"
          }
        }

        startup_probe {
          initial_delay_seconds = 10
          timeout_seconds       = 5
          period_seconds        = 10
          failure_threshold     = 12
          http_get {
            path = "/actuator/health/readiness"
            port = 8080
          }
        }

        liveness_probe {
          initial_delay_seconds = 30
          timeout_seconds       = 5
          period_seconds        = 30
          failure_threshold     = 3
          http_get {
            path = "/actuator/health/liveness"
            port = 8080
          }
        }

        dynamic "env" {
          for_each = merge({
            DATABASE_URL                   = local.db_url
            DATABASE_USER                  = local.db_user
            ALERTYSENSE_WORK_DIR           = "/tmp/alertysense/work"
            ALERTYSENSE_AGENT_RUNNER       = "cloud-run-job"
            ALERTYSENSE_AGENT_JOB          = google_cloud_run_v2_job.agent[0].id
            ALERTYSENSE_WORKSPACE_BUCKET   = google_storage_bucket.workspaces.name
            ALERTYSENSE_INBOX_ALERTS_SUB   = google_pubsub_subscription.alerts.id
            ALERTYSENSE_INBOX_ERRORS_SUB   = google_pubsub_subscription.errors.id
            ALERTYSENSE_MAX_INVESTIGATIONS = tostring(var.max_concurrent_investigations)
            ALERTYSENSE_IAP_AUDIENCE       = local.iap_audience
            ALERTYSENSE_GCP_PROJECT        = var.project_id
            ALERTYSENSE_TEAM_NAME          = var.team_name
            ALERTYSENSE_ENV                = var.environment
            ALERTYSENSE_INFRA_VERSION      = local.infra_version
            CLOUD_PROVIDER                 = "gcp"
            },
          var.enable_iam_db_auth ? { DATABASE_PASSWORD = "" } : {})
          content {
            name  = env.key
            value = env.value
          }
        }

        dynamic "env" {
          for_each = var.enable_iam_db_auth ? {
            ALERTYSENSE_MASTER_KEY = local.master_key_secret_id
            } : {
            DATABASE_PASSWORD      = local.db_password_secret_id
            ALERTYSENSE_MASTER_KEY = local.master_key_secret_id
          }
          content {
            name = env.key
            value_from {
              secret_key_ref {
                name = env.value
                key  = "latest"
              }
            }
          }
        }
      }
    }
  }

  traffic {
    percent         = 100
    latest_revision = true
  }

  lifecycle {
    ignore_changes = [
      template[0].metadata[0].annotations["client.knative.dev/user-image"],
      template[0].metadata[0].annotations["run.googleapis.com/client-version"],
      template[0].metadata[0].annotations["run.googleapis.com/sandbox"],
      metadata[0].annotations["serving.knative.dev/creator"],
      metadata[0].annotations["serving.knative.dev/lastModifier"],
      metadata[0].annotations["run.googleapis.com/ingress-status"],
      metadata[0].annotations["run.googleapis.com/launch-stage"],
      metadata[0].labels["cloud.googleapis.com/location"],
    ]
  }

  depends_on = [
    google_project_service.required,
    google_secret_manager_secret_iam_member.app,
    google_sql_database.db,
    google_sql_user.app,
    google_sql_user.app_iam,
  ]
}

resource "google_cloud_run_service_iam_member" "operators" {
  for_each = var.deploy_app ? toset(var.operator_members) : toset([])
  project  = var.project_id
  location = var.region
  service  = google_cloud_run_service.app[0].name
  role     = "roles/run.developer"
  member   = each.value
}
