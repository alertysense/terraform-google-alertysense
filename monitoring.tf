# Cloud Monitoring Pub/Sub notification channel + optional Terraform-managed alert policies per catalog service.

resource "google_monitoring_notification_channel" "inbox" {
  project      = var.project_id
  display_name = "AlertySense inbox"
  type         = "pubsub"
  labels = {
    topic = google_pubsub_topic.alerts.id
  }
  user_labels = local.labels

  depends_on = [google_project_service.required]
}

resource "google_pubsub_topic_iam_member" "monitoring_publisher" {
  project = var.project_id
  topic   = google_pubsub_topic.alerts.name
  role    = "roles/pubsub.publisher"
  member  = "serviceAccount:service-${data.google_project.host.number}@gcp-sa-monitoring-notification.iam.gserviceaccount.com"

  depends_on = [google_monitoring_notification_channel.inbox]
}

locals {
  policy_labels        = { "managed-by" = local.name }
  policy_documentation = "Managed by AlertySense Terraform module. AlertySense opens an incident, notifies on-call, and investigates."
}

resource "google_monitoring_alert_policy" "five_xx" {
  for_each              = local.five_xx_policies
  project               = var.project_id
  display_name          = "AlertySense :: ${each.key} :: 5xx ratio > ${var.five_xx_ratio_threshold * 100}%"
  combiner              = "OR"
  notification_channels = local.notification_channels
  user_labels           = merge(local.policy_labels, { service = each.key })

  conditions {
    display_name = "5xx ratio above ${var.five_xx_ratio_threshold * 100}% for 5 minutes"
    condition_threshold {
      filter             = "resource.type=\"cloud_run_revision\" AND resource.labels.service_name=\"${each.value.workload}\" AND metric.type=\"run.googleapis.com/request_count\" AND metric.labels.response_code_class=\"5xx\""
      denominator_filter = "resource.type=\"cloud_run_revision\" AND resource.labels.service_name=\"${each.value.workload}\" AND metric.type=\"run.googleapis.com/request_count\""
      comparison         = "COMPARISON_GT"
      threshold_value    = var.five_xx_ratio_threshold
      duration           = "300s"
      aggregations {
        alignment_period     = "60s"
        per_series_aligner   = "ALIGN_RATE"
        cross_series_reducer = "REDUCE_SUM"
        group_by_fields      = ["resource.label.service_name"]
      }
      denominator_aggregations {
        alignment_period     = "60s"
        per_series_aligner   = "ALIGN_RATE"
        cross_series_reducer = "REDUCE_SUM"
        group_by_fields      = ["resource.label.service_name"]
      }
      trigger {
        count = 1
      }
    }
  }

  alert_strategy {
    auto_close = "1800s"
  }

  documentation {
    content   = local.policy_documentation
    mime_type = "text/markdown"
  }

  depends_on = [google_monitoring_monitored_project.watched]
}

resource "google_monitoring_alert_policy" "job_failed" {
  for_each              = local.job_fail_policies
  project               = var.project_id
  display_name          = "AlertySense :: ${each.key} :: job execution failed"
  combiner              = "OR"
  notification_channels = local.notification_channels
  user_labels           = merge(local.policy_labels, { service = each.key })

  conditions {
    display_name = "Execution failed"
    condition_threshold {
      filter          = "resource.type=\"cloud_run_job\" AND resource.labels.job_name=\"${each.value.workload}\" AND metric.type=\"run.googleapis.com/job/completed_execution_count\" AND metric.labels.result=\"failed\""
      comparison      = "COMPARISON_GT"
      threshold_value = 0
      duration        = "0s"
      aggregations {
        alignment_period     = "60s"
        per_series_aligner   = "ALIGN_DELTA"
        cross_series_reducer = "REDUCE_SUM"
        group_by_fields      = ["resource.label.job_name"]
      }
      trigger {
        count = 1
      }
    }
  }

  alert_strategy {
    auto_close = "1800s"
  }

  documentation {
    content   = local.policy_documentation
    mime_type = "text/markdown"
  }

  depends_on = [google_monitoring_monitored_project.watched]
}

resource "google_monitoring_alert_policy" "restarts" {
  for_each              = local.restart_policies
  project               = var.project_id
  display_name          = "AlertySense :: ${each.key} :: container restarts"
  combiner              = "OR"
  notification_channels = local.notification_channels
  user_labels           = merge(local.policy_labels, { service = each.key })

  conditions {
    display_name = "More than ${var.gke_restart_threshold} restarts in 10 minutes"
    condition_threshold {
      filter          = "resource.type=\"k8s_container\" AND resource.labels.cluster_name=\"${each.value.cluster}\" AND resource.labels.namespace_name=\"${each.value.namespace}\" AND resource.labels.pod_name=starts_with(\"${each.value.workload}-\") AND metric.type=\"kubernetes.io/container/restart_count\""
      comparison      = "COMPARISON_GT"
      threshold_value = var.gke_restart_threshold
      duration        = "0s"
      aggregations {
        alignment_period     = "600s"
        per_series_aligner   = "ALIGN_DELTA"
        cross_series_reducer = "REDUCE_SUM"
        group_by_fields      = ["resource.label.namespace_name"]
      }
      trigger {
        count = 1
      }
    }
  }

  alert_strategy {
    auto_close = "1800s"
  }

  documentation {
    content   = local.policy_documentation
    mime_type = "text/markdown"
  }

  depends_on = [google_monitoring_monitored_project.watched]
}

resource "google_monitoring_uptime_check_config" "service" {
  for_each     = local.uptime_policies
  project      = var.project_id
  display_name = "AlertySense :: ${each.key}"
  timeout      = "10s"
  period       = "60s"

  http_check {
    path         = "/"
    port         = 443
    use_ssl      = true
    validate_ssl = true
  }

  monitored_resource {
    type = "uptime_url"
    labels = {
      project_id = var.project_id
      host       = each.value.hostname
    }
  }

  user_labels = merge(local.policy_labels, { service = each.key })
}

resource "google_monitoring_alert_policy" "uptime" {
  for_each              = local.uptime_policies
  project               = var.project_id
  display_name          = "AlertySense :: ${each.key} :: uptime check failing"
  combiner              = "OR"
  notification_channels = local.notification_channels
  user_labels           = merge(local.policy_labels, { service = each.key })

  conditions {
    display_name = "${each.value.hostname} unreachable"
    condition_threshold {
      filter          = "resource.type=\"uptime_url\" AND metric.type=\"monitoring.googleapis.com/uptime_check/check_passed\" AND metric.labels.check_id=\"${google_monitoring_uptime_check_config.service[each.key].uptime_check_id}\""
      comparison      = "COMPARISON_GT"
      threshold_value = 1
      duration        = "60s"
      aggregations {
        alignment_period     = "60s"
        per_series_aligner   = "ALIGN_NEXT_OLDER"
        cross_series_reducer = "REDUCE_COUNT_FALSE"
        group_by_fields      = ["resource.label.host"]
      }
      trigger {
        count = 1
      }
    }
  }

  alert_strategy {
    auto_close = "1800s"
  }

  documentation {
    content   = local.policy_documentation
    mime_type = "text/markdown"
  }
}
