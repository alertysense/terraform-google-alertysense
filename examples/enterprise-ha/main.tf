terraform {
  required_version = ">= 1.6.0"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = ">= 5.40.0, < 7.0.0"
    }
    google-beta = {
      source  = "hashicorp/google-beta"
      version = ">= 5.40.0, < 7.0.0"
    }
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
}

provider "google-beta" {
  project = var.project_id
  region  = var.region
}

module "alertysense" {
  source = "../../"

  project_id       = var.project_id
  region           = var.region
  team_name        = var.team_name
  environment      = "production"
  enable_apis      = false # Managed centrally by enterprise landing zone
  app_image        = var.app_image
  agent_image      = var.agent_image
  iap_members      = var.iap_members
  operator_members = var.operator_members
  watched_projects = var.watched_projects

  # Production HA, passwordless Cloud SQL IAM Auth, Private IP, and Customer-Managed Encryption Keys (CMEK)
  high_availability           = true
  enable_iam_db_auth          = true
  db_tier                     = "db-custom-2-7680"
  db_disk_autoresize_limit_gb = 100
  deletion_protection         = true
  private_network             = var.private_network
  vpc_connector               = var.vpc_connector
  kms_key_name                = var.kms_key_name

  # Optional BYO Secret Manager secrets (keeps secret values out of Terraform state)
  existing_db_password_secret_id = var.existing_db_password_secret_id
  existing_master_key_secret_id  = var.existing_master_key_secret_id

  self_monitoring_notification_channels = var.self_monitoring_notification_channels
}
