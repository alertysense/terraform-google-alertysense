# Zero-setup Secret Manager bootstrap with optional BYO secrets for enterprise Vault/KMS workflows.
# Integration secrets (GitHub, Slack, SMTP, external LLM keys) are entered in the UI and encrypted with master_key.

locals {
  create_db_password_secret = !var.enable_iam_db_auth && var.existing_db_password_secret_id == null
}

resource "random_password" "db_password" {
  count   = local.create_db_password_secret ? 1 : 0
  length  = 32
  special = false
}

resource "random_bytes" "master_key" {
  count  = var.existing_master_key_secret_id == null ? 1 : 0
  length = 32
}

resource "google_secret_manager_secret" "managed_db_password" {
  count     = local.create_db_password_secret ? 1 : 0
  project   = var.project_id
  secret_id = "${local.name}-db-password"
  labels    = local.labels

  replication {
    dynamic "auto" {
      for_each = var.kms_key_name == null ? [1] : []
      content {}
    }
    dynamic "user_managed" {
      for_each = var.kms_key_name == null ? [] : [1]
      content {
        replicas {
          location = var.region
          customer_managed_encryption {
            kms_key_name = var.kms_key_name
          }
        }
      }
    }
  }

  depends_on = [google_project_service.required]
}

resource "google_secret_manager_secret_version" "managed_db_password" {
  count       = local.create_db_password_secret ? 1 : 0
  secret      = google_secret_manager_secret.managed_db_password[0].id
  secret_data = random_password.db_password[0].result
}

resource "google_secret_manager_secret" "managed_master_key" {
  count     = var.existing_master_key_secret_id == null ? 1 : 0
  project   = var.project_id
  secret_id = "${local.name}-master-key"
  labels    = local.labels

  replication {
    dynamic "auto" {
      for_each = var.kms_key_name == null ? [1] : []
      content {}
    }
    dynamic "user_managed" {
      for_each = var.kms_key_name == null ? [] : [1]
      content {
        replicas {
          location = var.region
          customer_managed_encryption {
            kms_key_name = var.kms_key_name
          }
        }
      }
    }
  }

  depends_on = [google_project_service.required]
}

resource "google_secret_manager_secret_version" "managed_master_key" {
  count       = var.existing_master_key_secret_id == null ? 1 : 0
  secret      = google_secret_manager_secret.managed_master_key[0].id
  secret_data = random_bytes.master_key[0].base64
}

data "google_secret_manager_secret_version" "existing_db_password" {
  count   = !var.enable_iam_db_auth && var.existing_db_password_secret_id != null ? 1 : 0
  project = var.project_id
  secret  = var.existing_db_password_secret_id
}

locals {
  db_password_secret_id = var.enable_iam_db_auth ? "" : coalesce(var.existing_db_password_secret_id, try(google_secret_manager_secret.managed_db_password[0].secret_id, ""))
  master_key_secret_id  = coalesce(var.existing_master_key_secret_id, try(google_secret_manager_secret.managed_master_key[0].secret_id, ""))
  db_password_value     = var.enable_iam_db_auth ? "" : (var.existing_db_password_secret_id == null ? random_password.db_password[0].result : data.google_secret_manager_secret_version.existing_db_password[0].secret_data)
  base_secret_refs      = var.enable_iam_db_auth ? { master_key = local.master_key_secret_id } : { db_password = local.db_password_secret_id, master_key = local.master_key_secret_id }
  app_secret_refs       = merge(local.base_secret_refs, var.existing_integration_secret_ids)
}

resource "google_secret_manager_secret_iam_member" "app" {
  for_each  = local.app_secret_refs
  project   = var.project_id
  secret_id = each.value
  role      = "roles/secretmanager.secretAccessor"
  member    = "serviceAccount:${google_service_account.app.email}"
}
