variable "project_id" {
  type = string
}

variable "region" {
  type    = string
  default = "europe-west1"
}

variable "team_name" {
  type    = string
  default = "Platform Engineering"
}

variable "app_image" {
  type = string
}

variable "agent_image" {
  type = string
}

variable "iap_members" {
  type = list(string)
}

variable "operator_members" {
  type    = list(string)
  default = []
}

variable "watched_projects" {
  type    = list(string)
  default = []
}

variable "private_network" {
  type        = string
  description = "VPC self-link for Cloud SQL Private IP."
}

variable "vpc_connector" {
  type        = string
  description = "Serverless VPC Access connector resource path for Cloud Run."
}

variable "kms_key_name" {
  type    = string
  default = null
}

variable "existing_db_password_secret_id" {
  type    = string
  default = null
}

variable "existing_master_key_secret_id" {
  type    = string
  default = null
}

variable "self_monitoring_notification_channels" {
  type    = list(string)
  default = []
}
