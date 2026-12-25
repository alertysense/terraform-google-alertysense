data "google_project" "host" {
  project_id = var.project_id
}

locals {
  name          = var.name
  app_count     = var.deploy_app ? 1 : 0
  infra_version = "0.0.18"

  labels = merge(
    {
      "app"         = local.name
      "environment" = lower(replace(var.environment, "/[^a-z0-9_-]/", "-"))
      "managed-by"  = "terraform"
    },
    var.labels,
  )

  all_watched_projects = distinct(concat([var.project_id], var.watched_projects))
  other_watched        = toset([for p in local.all_watched_projects : p if p != var.project_id])

  watched_roles = [
    "roles/logging.viewer",
    "roles/monitoring.viewer",
    "roles/run.viewer",
    "roles/container.viewer",
  ]

  watched_grants = merge([
    for p in local.all_watched_projects : {
      for r in local.watched_roles : "${p}:${r}" => { project = p, role = r }
    }
  ]...)

  project_sinks = var.log_sink_folder_id == null ? toset(local.all_watched_projects) : toset([])

  # Captures ERROR+ logs from Cloud Run and GKE while excluding AlertySense's own logs to prevent feedback loops.
  error_filter = join(" AND ", [
    "severity >= ERROR",
    "(resource.type=\"cloud_run_revision\" OR resource.type=\"cloud_run_job\" OR resource.type=\"k8s_container\")",
    "NOT (resource.type=\"cloud_run_revision\" AND resource.labels.service_name=\"${local.name}\")",
    "NOT (resource.type=\"cloud_run_job\" AND resource.labels.job_name=\"${local.name}-agent\")",
  ])

  catalog_services      = [for s in var.services : merge(s, { project = coalesce(s.project, var.project_id) })]
  alerting_services     = { for s in local.catalog_services : s.name => s if s.alerts }
  five_xx_policies      = contains(var.alert_policy_kinds, "cloud_run_5xx") ? { for k, s in local.alerting_services : k => s if s.platform == "CLOUD_RUN" } : {}
  job_fail_policies     = contains(var.alert_policy_kinds, "job_failed") ? { for k, s in local.alerting_services : k => s if s.platform == "CLOUD_RUN_JOB" } : {}
  restart_policies      = contains(var.alert_policy_kinds, "gke_restarts") ? { for k, s in local.alerting_services : k => s if s.platform == "GKE" } : {}
  uptime_policies       = contains(var.alert_policy_kinds, "uptime") ? { for k, s in local.alerting_services : k => s if s.hostname != null } : {}
  notification_channels = concat([google_monitoring_notification_channel.inbox.id], var.extra_notification_channels)
}
