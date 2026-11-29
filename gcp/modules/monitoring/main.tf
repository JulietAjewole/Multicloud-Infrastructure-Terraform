resource "google_monitoring_notification_channel" "email" {
  count        = var.alarm_email == "" ? 0 : 1
  project      = var.project_id
  display_name = "Database email alerts"
  type         = "email"

  labels = {
    email_address = var.alarm_email
  }
}

resource "google_monitoring_alert_policy" "database_cpu" {
  project      = var.project_id
  display_name = "${var.name_prefix}-postgres-cpu-high"
  combiner     = "OR"

  conditions {
    display_name = "Cloud SQL CPU above 80%"

    condition_threshold {
      filter          = "resource.type=\"cloudsql_database\" AND metric.type=\"cloudsql.googleapis.com/database/cpu/utilization\""
      duration        = "600s"
      comparison      = "COMPARISON_GT"
      threshold_value = 0.80

      aggregations {
        alignment_period   = "300s"
        per_series_aligner = "ALIGN_MEAN"
      }
    }
  }

  notification_channels = google_monitoring_notification_channel.email[*].name

  alert_strategy {
    auto_close = "1800s"
  }
}

resource "google_storage_bucket" "application_logs" {
  name                        = "${substr("${replace(var.project_id, "_", "-")}-${var.name_prefix}-app-logs", 0, 54)}-${random_id.log_bucket_suffix.hex}"
  project                     = var.project_id
  location                    = var.region
  uniform_bucket_level_access = true
  force_destroy               = false
  public_access_prevention    = "enforced"

  versioning {
    enabled = true
  }

  logging {
    log_bucket        = google_storage_bucket.access_logs.name
    log_object_prefix = "application-bucket-access/"
  }

  retention_policy {
    retention_period = 2592000
    is_locked        = true
  }

  depends_on = [google_storage_bucket_iam_member.access_log_writer]
}

resource "google_storage_bucket" "access_logs" {
  #checkov:skip=CKV_GCP_62: The access-log destination bucket must not log to itself, which would create recursive audit logging.
  name                        = "${substr("${replace(var.project_id, "_", "-")}-${var.name_prefix}-access-logs", 0, 54)}-${random_id.log_bucket_suffix.hex}"
  project                     = var.project_id
  location                    = var.region
  uniform_bucket_level_access = true
  force_destroy               = false
  public_access_prevention    = "enforced"

  versioning {
    enabled = true
  }

  lifecycle_rule {
    action {
      type = "Delete"
    }

    condition {
      age        = 30
      with_state = "LIVE"
    }
  }

  lifecycle_rule {
    action {
      type = "Delete"
    }

    condition {
      days_since_noncurrent_time = 30
      with_state                 = "ARCHIVED"
    }
  }
}

resource "random_id" "log_bucket_suffix" {
  byte_length = 4
}

resource "google_storage_bucket_iam_member" "access_log_writer" {
  bucket = google_storage_bucket.access_logs.name
  role   = "roles/storage.objectCreator"
  member = "group:cloud-storage-analytics@google.com"
}

resource "google_logging_project_sink" "application" {
  project                = var.project_id
  name                   = "${var.name_prefix}-application-sink"
  destination            = "storage.googleapis.com/${google_storage_bucket.application_logs.name}"
  filter                 = "resource.type=\"gce_instance\""
  unique_writer_identity = true
}

resource "google_storage_bucket_iam_member" "application_log_writer" {
  bucket = google_storage_bucket.application_logs.name
  role   = "roles/storage.objectCreator"
  member = google_logging_project_sink.application.writer_identity
}

resource "google_monitoring_alert_policy" "instance_cpu" {
  project      = var.project_id
  display_name = "${var.name_prefix}-instance-cpu-high"
  combiner     = "OR"

  conditions {
    display_name = "Compute CPU above 80%"

    condition_threshold {
      filter          = "resource.type=\"gce_instance\" AND metric.type=\"compute.googleapis.com/instance/cpu/utilization\""
      duration        = "600s"
      comparison      = "COMPARISON_GT"
      threshold_value = 0.80

      aggregations {
        alignment_period   = "300s"
        per_series_aligner = "ALIGN_MEAN"
      }
    }
  }

  notification_channels = google_monitoring_notification_channel.email[*].name

  alert_strategy {
    auto_close = "1800s"
  }
}
