resource "google_compute_global_address" "postgres_services" {
  name          = "${var.name_prefix}-postgres-range"
  purpose       = "VPC_PEERING"
  address_type  = "INTERNAL"
  address       = split("/", var.database_network_cidr)[0]
  prefix_length = tonumber(split("/", var.database_network_cidr)[1])
  network       = var.network_id
}

resource "google_service_networking_connection" "postgres" {
  network                 = var.network_id
  service                 = "servicenetworking.googleapis.com"
  reserved_peering_ranges = [google_compute_global_address.postgres_services.name]
}

resource "random_password" "database" {
  length           = 32
  special          = true
  override_special = "-_"
}

resource "google_sql_database_instance" "postgres" {
  name                = "${replace(var.name_prefix, "_", "-")}-postgres"
  project             = var.project_id
  region              = var.region
  database_version    = "POSTGRES_18"
  deletion_protection = true

  settings {
    tier    = var.database_tier
    edition = "ENTERPRISE"

    availability_type = "ZONAL"
    disk_type         = "PD_SSD"
    disk_size         = 20
    disk_autoresize   = true

    ip_configuration {
      ipv4_enabled                                  = false
      private_network                               = var.network_id
      enable_private_path_for_google_cloud_services = true
      ssl_mode                                      = "TRUSTED_CLIENT_CERTIFICATE_REQUIRED"
    }

    database_flags {
      name  = "log_duration"
      value = "on"
    }

    database_flags {
      name  = "log_connections"
      value = "on"
    }

    database_flags {
      name  = "log_hostname"
      value = "on"
    }

    database_flags {
      name  = "log_lock_waits"
      value = "on"
    }

    database_flags {
      name  = "log_checkpoints"
      value = "on"
    }

    database_flags {
      name  = "log_disconnections"
      value = "on"
    }

    database_flags {
      name  = "log_min_error_statement"
      value = "error"
    }

    database_flags {
      name  = "log_statement"
      value = "ddl"
    }

    database_flags {
      name  = "cloudsql.enable_pgaudit"
      value = "on"
    }

    database_flags {
      name  = "pgaudit.log"
      value = "ddl"
    }

    backup_configuration {
      enabled                        = true
      start_time                     = "03:00"
      point_in_time_recovery_enabled = true
      transaction_log_retention_days = 7

      backup_retention_settings {
        retained_backups = 7
        retention_unit   = "COUNT"
      }
    }
  }

  depends_on = [google_service_networking_connection.postgres]
}

resource "google_sql_database" "app" {
  name     = "appdb"
  project  = var.project_id
  instance = google_sql_database_instance.postgres.name
}

resource "google_sql_user" "app" {
  name     = var.database_admin_username
  project  = var.project_id
  instance = google_sql_database_instance.postgres.name
  password = random_password.database.result
}
