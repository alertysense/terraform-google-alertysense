output "sink_writer_identity" {
  description = "Grant roles/pubsub.publisher to this identity on AlertySense's errors topic."
  value       = google_logging_project_sink.errors.writer_identity
}
