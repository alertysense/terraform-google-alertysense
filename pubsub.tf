# Separate pull-only Pub/Sub topics for alerts, error logs, and dead letters (no public push webhook needed).

resource "google_pubsub_topic" "alerts" {
  name                       = "${local.name}-alerts-topic"
  project                    = var.project_id
  labels                     = local.labels
  kms_key_name               = var.kms_key_name
  message_retention_duration = "604800s"

  depends_on = [google_project_service.required]
}

resource "google_pubsub_topic" "errors" {
  name                       = "${local.name}-errors-topic"
  project                    = var.project_id
  labels                     = local.labels
  kms_key_name               = var.kms_key_name
  message_retention_duration = "604800s"

  depends_on = [google_project_service.required]
}

resource "google_pubsub_topic" "dead_letter" {
  name                       = "${local.name}-dead-letter-topic"
  project                    = var.project_id
  labels                     = local.labels
  kms_key_name               = var.kms_key_name
  message_retention_duration = "604800s"

  depends_on = [google_project_service.required]
}

resource "google_pubsub_subscription" "alerts" {
  name                       = "${local.name}-alerts-subscription"
  project                    = var.project_id
  topic                      = google_pubsub_topic.alerts.id
  labels                     = local.labels
  ack_deadline_seconds       = 60
  message_retention_duration = "604800s"

  expiration_policy {
    ttl = ""
  }

  retry_policy {
    minimum_backoff = "10s"
    maximum_backoff = "300s"
  }

  dead_letter_policy {
    dead_letter_topic     = google_pubsub_topic.dead_letter.id
    max_delivery_attempts = 10
  }
}

resource "google_pubsub_subscription" "errors" {
  name                       = "${local.name}-errors-subscription"
  project                    = var.project_id
  topic                      = google_pubsub_topic.errors.id
  labels                     = local.labels
  ack_deadline_seconds       = 60
  message_retention_duration = "604800s"

  expiration_policy {
    ttl = ""
  }

  retry_policy {
    minimum_backoff = "10s"
    maximum_backoff = "300s"
  }

  dead_letter_policy {
    dead_letter_topic     = google_pubsub_topic.dead_letter.id
    max_delivery_attempts = 5
  }
}

resource "google_pubsub_subscription" "dead_letter" {
  name                       = "${local.name}-dead-letter-subscription"
  project                    = var.project_id
  topic                      = google_pubsub_topic.dead_letter.id
  labels                     = local.labels
  message_retention_duration = "604800s"

  expiration_policy {
    ttl = ""
  }
}

resource "google_pubsub_subscription_iam_member" "app_alerts" {
  project      = var.project_id
  subscription = google_pubsub_subscription.alerts.name
  role         = "roles/pubsub.subscriber"
  member       = "serviceAccount:${google_service_account.app.email}"
}

resource "google_pubsub_subscription_iam_member" "app_errors" {
  project      = var.project_id
  subscription = google_pubsub_subscription.errors.name
  role         = "roles/pubsub.subscriber"
  member       = "serviceAccount:${google_service_account.app.email}"
}

locals {
  pubsub_agent = "serviceAccount:service-${data.google_project.host.number}@gcp-sa-pubsub.iam.gserviceaccount.com"
}

resource "google_pubsub_topic_iam_member" "dead_letter_publisher" {
  project = var.project_id
  topic   = google_pubsub_topic.dead_letter.name
  role    = "roles/pubsub.publisher"
  member  = local.pubsub_agent
}

resource "google_pubsub_subscription_iam_member" "dead_letter_alerts_source" {
  project      = var.project_id
  subscription = google_pubsub_subscription.alerts.name
  role         = "roles/pubsub.subscriber"
  member       = local.pubsub_agent
}

resource "google_pubsub_subscription_iam_member" "dead_letter_errors_source" {
  project      = var.project_id
  subscription = google_pubsub_subscription.errors.name
  role         = "roles/pubsub.subscriber"
  member       = local.pubsub_agent
}
