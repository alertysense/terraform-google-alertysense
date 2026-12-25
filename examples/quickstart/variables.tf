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

variable "environment" {
  type    = string
  default = "staging"
}

variable "deploy_app" {
  type    = bool
  default = true
}

variable "app_image" {
  type    = string
  default = ""
}

variable "agent_image" {
  type    = string
  default = ""
}

variable "iap_members" {
  type = list(string)
}

variable "watched_projects" {
  type    = list(string)
  default = []
}
