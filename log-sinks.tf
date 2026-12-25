# Streams ERROR+ logs from watched GCP projects into the AlertySense Pub/Sub errors topic in real time.

resource "google_logging_project_sink" "errors" {
  for_each               = local.project_sinks
  name                   = "${local.name}-errors"
  project                = each.key
  destination            = "pubsub.googleapis.com/${google_pubsub_topic.errors.id}"
  filter                 = local.error_filter
  description            = "AlertySense: ERROR+ logs from Cloud Run and GKE workloads"
  unique_writer_identity = true
}

resource "google_pubsub_topic_iam_member" "project_sink_writers" {
  for_each = google_logging_project_sink.errors
  project  = var.project_id
  topic    = google_pubsub_topic.errors.name
  role     = "roles/pubsub.publisher"
  member   = each.value.writer_identity
}

resource "google_logging_folder_sink" "errors" {
  count            = var.log_sink_folder_id == null ? 0 : 1
  name             = "${local.name}-errors"
  folder           = var.log_sink_folder_id
  destination      = "pubsub.googleapis.com/${google_pubsub_topic.errors.id}"
  filter           = local.error_filter
  description      = "AlertySense: ERROR+ logs from Cloud Run and GKE workloads across folder projects"
  include_children = true
}

resource "google_pubsub_topic_iam_member" "folder_sink_writer" {
  count   = length(google_logging_folder_sink.errors)
  project = var.project_id
  topic   = google_pubsub_topic.errors.name
  role    = "roles/pubsub.publisher"
  member  = google_logging_folder_sink.errors[0].writer_identity
}
