output "dashboard_url" {
  description = "IAP-protected AlertySense Cloud Run dashboard URL."
  value       = one(google_cloud_run_service.app[*].status[0].url)
}

output "service_account_email" {
  description = "AlertySense application service account email (used automatically via Workload Identity)."
  value       = google_service_account.app.email
}

output "agent_service_account_email" {
  description = "Isolated AI agent sandbox service account email."
  value       = google_service_account.agent.email
}

output "artifact_registry_repository" {
  description = "Docker Artifact Registry repository URL for pushing AlertySense images (if create_artifact_registry = true)."
  value       = var.create_artifact_registry ? "${var.region}-docker.pkg.dev/${var.project_id}/${google_artifact_registry_repository.images[0].repository_id}" : null
}

output "errors_topic_id" {
  description = "Pub/Sub errors topic resource ID (pass to the watched-project submodule for cross-team projects)."
  value       = google_pubsub_topic.errors.id
}

output "alerts_topic_id" {
  description = "Pub/Sub alerts topic resource ID (attach to Cloud Monitoring Pub/Sub notification channels)."
  value       = google_pubsub_topic.alerts.id
}

output "database_connection_name" {
  description = "Cloud SQL Postgres 17 connection name."
  value       = local.db_connection_name
}

output "iap_audience" {
  description = "Signed IAP JWT audience verified by the AlertySense backend."
  value       = local.iap_audience
}

output "alerts_subscription" {
  description = "Full Pub/Sub alerts subscription ID."
  value       = google_pubsub_subscription.alerts.id
}

output "errors_subscription" {
  description = "Full Pub/Sub error logs subscription ID."
  value       = google_pubsub_subscription.errors.id
}

output "dead_letter_subscription" {
  description = "Full Pub/Sub dead-letter subscription ID."
  value       = google_pubsub_subscription.dead_letter.id
}

output "error_sinks" {
  description = "Map of watched project ID → Log Router sink name."
  value       = { for k, v in google_logging_project_sink.errors : k => v.name }
}

output "notification_channel_id" {
  description = "Cloud Monitoring Pub/Sub notification channel ID routing alerts into AlertySense."
  value       = google_monitoring_notification_channel.inbox.id
}

output "infra_version" {
  description = "Version of the AlertySense GCP Terraform module deployed."
  value       = local.infra_version
}

output "integration_secret_paths" {
  description = "Secret Manager version paths granted to AlertySense via var.existing_integration_secret_ids."
  value       = { for k, id in var.existing_integration_secret_ids : k => "projects/${var.project_id}/secrets/${id}/versions/latest" }
}
