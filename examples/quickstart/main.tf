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
  environment      = var.environment
  deploy_app       = var.deploy_app
  app_image        = var.app_image
  agent_image      = var.agent_image
  iap_members      = var.iap_members
  watched_projects = var.watched_projects
}
