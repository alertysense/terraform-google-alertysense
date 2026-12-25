variable "project_id" {
  type        = string
  description = "Workload GCP project ID to connect to AlertySense."
}

variable "alertysense_service_account_email" {
  type        = string
  description = "AlertySense application service account email (from module.alertysense.service_account_email)."
}

variable "errors_topic_id" {
  type        = string
  description = "Full Pub/Sub errors topic resource ID (from module.alertysense.errors_topic_id)."
}

variable "sink_name" {
  type        = string
  default     = "alertysense-errors"
  description = "Name of the Cloud Logging sink created in project_id."
}
