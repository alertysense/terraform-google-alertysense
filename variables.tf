variable "project_id" {
  type        = string
  description = "Host GCP project ID where AlertySense (Cloud Run, Cloud SQL, Pub/Sub, Agent Job) is deployed."
}

variable "region" {
  type        = string
  default     = "europe-west1"
  description = "GCP region for Cloud Run, Cloud SQL, GCS, and Artifact Registry."
}

variable "name" {
  type        = string
  default     = "alertysense"
  description = "Base name prefix for AlertySense resources in the host project."

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,30}$", var.name))
    error_message = "name must be 3-31 lowercase alphanumeric characters or hyphens, starting with a letter."
  }
}

variable "team_name" {
  type        = string
  default     = "Platform Engineering"
  description = "Team name shown in the AlertySense workspace sidebar."
}

variable "environment" {
  type        = string
  default     = "production"
  description = "Environment label shown in the UI and applied to GCP resource labels (e.g. staging, production)."
}

variable "labels" {
  type        = map(string)
  default     = {}
  description = "Additional GCP labels merged onto all supported resources."
}

variable "enable_apis" {
  type        = bool
  default     = true
  description = "Automatically enable required GCP APIs in project_id. Set false if your platform team manages APIs centrally."
}

variable "create_artifact_registry" {
  type        = bool
  default     = true
  description = "Create a private Docker Artifact Registry repository in project_id for AlertySense images."
}

variable "deploy_app" {
  type        = bool
  default     = true
  description = "Deploy the Cloud Run app & agent Job. Set false on a first bootstrap apply if images are not pushed yet."
}

variable "app_image" {
  type        = string
  default     = ""
  description = "Full container image reference for the AlertySense app (e.g. europe-west1-docker.pkg.dev/my-proj/alertysense/app:1.0.0)."

  validation {
    condition     = !var.deploy_app || trimspace(var.app_image) != ""
    error_message = "app_image must be set when deploy_app is true."
  }
}

variable "agent_image" {
  type        = string
  default     = ""
  description = "Full container image reference for the non-root AI agent sandbox image."

  validation {
    condition     = !var.deploy_app || trimspace(var.agent_image) != ""
    error_message = "agent_image must be set when deploy_app is true."
  }
}

variable "iap_members" {
  type        = list(string)
  description = "IAM principals granted IAP dashboard access (e.g. [\"group:platform-team@example.com\"]). Never use allUsers."

  validation {
    condition     = length(var.iap_members) > 0 && alltrue([for m in var.iap_members : can(regex("^(group|user|domain):", m))])
    error_message = "iap_members must contain at least one principal prefixed with group:, user:, or domain: (public access is disallowed)."
  }
}

variable "operator_members" {
  type        = list(string)
  default     = []
  description = "Optional IAM principals granted roles/run.developer on the Cloud Run service for deployments/operations."
}

variable "watched_projects" {
  type        = list(string)
  default     = []
  description = "GCP project IDs to monitor (read-only viewer IAM + Log Router error sinks). Host project is included automatically unless omitted."
}

variable "configure_metrics_scope" {
  type        = bool
  default     = false
  description = "Attach watched_projects to the host project's Cloud Monitoring metrics scope (requires Monitoring Admin on watched projects)."
}

variable "log_sink_folder_id" {
  type        = string
  default     = null
  description = "Optional GCP folder ID for a single aggregated Log Router sink instead of per-project sinks."
}

variable "max_instances" {
  type        = number
  default     = 2
  description = "Maximum Cloud Run instances for the AlertySense service (min is always 1 for continuous Pub/Sub pulling)."
}

variable "max_concurrent_investigations" {
  type        = number
  default     = 2
  description = "Maximum concurrent AI agent sandbox jobs started by AlertySense."
}

variable "vertex_location" {
  type        = string
  default     = "global"
  description = "Default Vertex AI location passed to the agent sandbox (global is recommended for Gemini 3.x / 4.x models)."
}

variable "high_availability" {
  type        = bool
  default     = false
  description = "Enable REGIONAL Cloud SQL high availability (automatic failover). Recommended for production."
}

variable "enable_iam_db_auth" {
  type        = bool
  default     = false
  description = "Use passwordless Cloud SQL IAM Database Authentication (short-lived IAM tokens) instead of a static DB password."
}

variable "db_tier" {
  type        = string
  default     = "db-custom-1-3840"
  description = "Cloud SQL Postgres 17 machine tier."
}

variable "db_backup_location" {
  type        = string
  default     = "eu"
  description = "Multi-region or region for Cloud SQL automated backups (e.g. eu, us, asia)."
}

variable "db_disk_autoresize_limit_gb" {
  type        = number
  default     = 50
  description = "Maximum Cloud SQL disk auto-resize cap in GB (prevents unbounded storage bills)."
}

variable "deletion_protection" {
  type        = bool
  default     = true
  description = "Protect the Cloud SQL instance from accidental Terraform destruction."
}

variable "private_network" {
  type        = string
  default     = null
  description = "Optional VPC self-link for Cloud SQL Private IP (disables Cloud SQL Public IP when set; pair with vpc_connector)."
}

variable "vpc_connector" {
  type        = string
  default     = ""
  description = "Optional Serverless VPC Access connector path for Cloud Run (required when private_network is set for Private-IP-only Cloud SQL)."
}

variable "vpc_egress" {
  type        = string
  default     = "private-ranges-only"
  description = "Cloud Run VPC egress mode when vpc_connector is set: private-ranges-only (default) or all-traffic (for strict Cloud NAT / egress firewall routing)."

  validation {
    condition     = contains(["private-ranges-only", "all-traffic"], var.vpc_egress)
    error_message = "vpc_egress must be private-ranges-only or all-traffic."
  }
}

variable "ingress" {
  type        = string
  default     = "all"
  description = "Cloud Run ingress setting: all (protected by native IAP), internal-and-cloud-load-balancing (for Cloud Armor / custom LB), or internal."

  validation {
    condition     = contains(["all", "internal", "internal-and-cloud-load-balancing"], var.ingress)
    error_message = "ingress must be all, internal, or internal-and-cloud-load-balancing."
  }
}

variable "kms_key_name" {
  type        = string
  default     = null
  description = "Optional Cloud KMS CryptoKey resource ID for customer-managed encryption (CMEK) on Cloud SQL, GCS, Pub/Sub, and Secret Manager."
}

variable "existing_db_password_secret_id" {
  type        = string
  default     = null
  description = "Optional existing Secret Manager secret_id for the DB password (avoids storing a generated password in Terraform state)."
}

variable "existing_master_key_secret_id" {
  type        = string
  default     = null
  description = "Optional existing Secret Manager secret_id for the 32-byte base64 ALERTYSENSE_MASTER_KEY."
}

variable "existing_integration_secret_ids" {
  type        = map(string)
  default     = {}
  description = "Optional map of customer-created Secret Manager secret_ids (e.g. GitHub, Atlassian, Slack, SMTP, AI) granted least-privilege secretAccessor to the AlertySense app service account."
}

variable "self_monitoring_notification_channels" {
  type        = list(string)
  default     = []
  description = "Cloud Monitoring notification channel IDs for AlertySense self-health alerts (dead-letter, lag, 5xx)."
}

variable "services" {
  description = "Optional catalog services for Terraform-managed Cloud Monitoring alert policies (leave empty when managing services in the AlertySense UI)."
  type = list(object({
    name      = string
    platform  = string
    workload  = string
    project   = optional(string)
    location  = optional(string)
    cluster   = optional(string)
    namespace = optional(string)
    hostname  = optional(string)
    alerts    = optional(bool, true)
  }))
  default = []

  validation {
    condition     = alltrue([for s in var.services : contains(["CLOUD_RUN", "CLOUD_RUN_JOB", "GKE"], s.platform)])
    error_message = "platform must be CLOUD_RUN, CLOUD_RUN_JOB or GKE."
  }
}

variable "alert_policy_kinds" {
  type        = set(string)
  description = "Alert policies to create per matching service in var.services: cloud_run_5xx, job_failed, gke_restarts, uptime."
  default     = ["cloud_run_5xx", "job_failed", "gke_restarts", "uptime"]
}

variable "five_xx_ratio_threshold" {
  type        = number
  description = "Cloud Run 5xx ratio (0-1) that triggers an alert after 5 minutes."
  default     = 0.05
}

variable "gke_restart_threshold" {
  type        = number
  description = "Container restarts within 10 minutes that trigger an alert."
  default     = 2
}

variable "extra_notification_channels" {
  type        = list(string)
  description = "Additional Cloud Monitoring notification channel IDs attached to every service alert policy."
  default     = []
}
