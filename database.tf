# Cloud SQL Postgres 17 with enforced SSL, PITR, audit logging flags, 50 GB disk cap, and optional HA + Private IP + CMEK.
resource "google_sql_database_instance" "db" {
  name                = "${local.name}-db"
  project             = var.project_id
  region              = var.region
  database_version    = "POSTGRES_17"
  deletion_protection = var.deletion_protection
  encryption_key_name = var.kms_key_name

  settings {
    tier                  = var.db_tier
    edition               = "ENTERPRISE"
    availability_type     = var.high_availability ? "REGIONAL" : "ZONAL"
    disk_type             = "PD_SSD"
    disk_autoresize       = true
    disk_autoresize_limit = var.db_disk_autoresize_limit_gb
    user_labels           = local.labels

    backup_configuration {
      enabled                        = true
      point_in_time_recovery_enabled = true
      location                       = var.db_backup_location
      transaction_log_retention_days = 7
      backup_retention_settings {
        retention_unit   = "COUNT"
        retained_backups = 7
      }
    }

    maintenance_window {
      day  = 1
      hour = 0
    }

    #trivy:ignore:GCP-0017 When private_network is null, access is connector-only with zero authorized networks; set private_network for Private IP.
    ip_configuration {
      ipv4_enabled                                  = var.private_network == null
      private_network                               = var.private_network
      enable_private_path_for_google_cloud_services = var.private_network != null
      ssl_mode                                      = "ENCRYPTED_ONLY"
    }

    database_flags {
      name  = "log_connections"
      value = "on"
    }
    database_flags {
      name  = "log_disconnections"
      value = "on"
    }
    database_flags {
      name  = "log_checkpoints"
      value = "on"
    }
    database_flags {
      name  = "log_lock_waits"
      value = "on"
    }
    database_flags {
      name  = "log_temp_files"
      value = "0"
    }
    database_flags {
      name  = "cloudsql.iam_authentication"
      value = var.enable_iam_db_auth ? "on" : "off"
    }

    insights_config {
      query_insights_enabled = true
    }
  }

  depends_on = [google_project_service.required]
}

resource "google_sql_database" "db" {
  name     = local.name
  project  = var.project_id
  instance = google_sql_database_instance.db.name
}

resource "google_sql_user" "app" {
  count    = var.enable_iam_db_auth ? 0 : 1
  name     = local.name
  project  = var.project_id
  instance = google_sql_database_instance.db.name
  password = local.db_password_value
}

resource "google_sql_user" "app_iam" {
  count    = var.enable_iam_db_auth ? 1 : 0
  name     = trimsuffix(google_service_account.app.email, ".gserviceaccount.com")
  type     = "CLOUD_IAM_SERVICE_ACCOUNT"
  project  = var.project_id
  instance = google_sql_database_instance.db.name
}

locals {
  db_connection_name = google_sql_database_instance.db.connection_name
  db_user            = var.enable_iam_db_auth ? trimsuffix(google_service_account.app.email, ".gserviceaccount.com") : local.name
  db_url_params = compact([
    "cloudSqlInstance=${local.db_connection_name}",
    "socketFactory=com.google.cloud.sql.postgres.SocketFactory",
    var.private_network != null ? "ipTypes=PRIVATE" : "",
    var.enable_iam_db_auth ? "enableIamAuth=true" : "",
  ])
  db_url = "jdbc:postgresql:///${local.name}?${join("&", local.db_url_params)}"
}
