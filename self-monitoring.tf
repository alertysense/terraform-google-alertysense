# Self-monitoring Cloud Monitoring alert policies for AlertySense itself (never routed into its own Pub/Sub inbox).

resource "google_monitoring_alert_policy" "self_dead_letter" {
  project               = var.project_id
  display_name          = "AlertySense (self) :: dead-letter backlog"
  combiner              = "OR"
  notification_channels = var.self_monitoring_notification_channels
  user_labels           = merge(local.labels, { "scope" = "self" })

  documentation {
    content   = "Messages reached ${google_pubsub_subscription.dead_letter.name} after repeated processing failures."
    mime_type = "text/markdown"
  }

  conditions {
    display_name = "Dead-letter undelivered messages > 0"
    condition_threshold {
      filter          = "resource.type = \"pubsub_subscription\" AND resource.labels.subscription_id = \"${google_pubsub_subscription.dead_letter.name}\" AND metric.type = \"pubsub.googleapis.com/subscription/num_undelivered_messages\""
      comparison      = "COMPARISON_GT"
      threshold_value = 0
      duration        = "300s"
      aggregations {
        alignment_period   = "60s"
        per_series_aligner = "ALIGN_MAX"
      }
    }
  }

  depends_on = [google_project_service.required]
}

resource "google_monitoring_alert_policy" "self_intake_lag" {
  project               = var.project_id
  display_name          = "AlertySense (self) :: intake lag > 5 min"
  combiner              = "OR"
  notification_channels = var.self_monitoring_notification_channels
  user_labels           = merge(local.labels, { "scope" = "self" })

  documentation {
    content   = "AlertySense is falling behind on ${google_pubsub_subscription.errors.name} (oldest unacked message > 5 minutes)."
    mime_type = "text/markdown"
  }

  conditions {
    display_name = "Oldest unacked message age > 300s"
    condition_threshold {
      filter          = "resource.type = \"pubsub_subscription\" AND resource.labels.subscription_id = \"${google_pubsub_subscription.errors.name}\" AND metric.type = \"pubsub.googleapis.com/subscription/oldest_unacked_message_age\""
      comparison      = "COMPARISON_GT"
      threshold_value = 300
      duration        = "300s"
      aggregations {
        alignment_period   = "60s"
        per_series_aligner = "ALIGN_MAX"
      }
    }
  }

  depends_on = [google_project_service.required]
}

resource "google_monitoring_alert_policy" "self_cloud_run_5xx" {
  count                 = local.app_count
  project               = var.project_id
  display_name          = "AlertySense (self) :: Cloud Run 5xx errors"
  combiner              = "OR"
  notification_channels = var.self_monitoring_notification_channels
  user_labels           = merge(local.labels, { "scope" = "self" })

  documentation {
    content   = "The AlertySense Cloud Run service (${local.name}) is returning 5xx responses."
    mime_type = "text/markdown"
  }

  conditions {
    display_name = "5xx response count > 5 in 5m"
    condition_threshold {
      filter          = "resource.type = \"cloud_run_revision\" AND resource.labels.service_name = \"${local.name}\" AND metric.type = \"run.googleapis.com/request_count\" AND metric.labels.response_code_class = \"5xx\""
      comparison      = "COMPARISON_GT"
      threshold_value = 5
      duration        = "300s"
      aggregations {
        alignment_period   = "300s"
        per_series_aligner = "ALIGN_SUM"
      }
    }
  }

  depends_on = [google_project_service.required]
}
