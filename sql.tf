resource "google_sql_database_instance" "main" {
  name             = "fin-postgres"
  database_version = "POSTGRES_16"
  region           = var.region

  # Terraform에서 지우려면 이 값을 먼저 false로 바꿔 적용해야 한다.
  deletion_protection = true

  settings {
    edition           = "ENTERPRISE"
    tier              = "db-g1-small"
    availability_type = "ZONAL"

    disk_type             = "PD_SSD"
    disk_size             = 10
    disk_autoresize       = true
    disk_autoresize_limit = 50

    # 콘솔이나 gcloud로도 지우지 못하게 한다.
    deletion_protection_enabled = true

    location_preference {
      zone = var.zone
    }

    ip_configuration {
      ipv4_enabled    = false
      private_network = google_compute_network.main.id
      # Cloud SQL Auth Proxy(커넥터)로만 접속한다.
      ssl_mode = "TRUSTED_CLIENT_CERTIFICATE_REQUIRED"
    }

    backup_configuration {
      enabled                        = true
      point_in_time_recovery_enabled = true
      transaction_log_retention_days = 7
      # 03:00 KST. 상품 수집(04:00), 캘린더 수집(05:17), 메일 발송(09:00) 전에 끝난다.
      start_time = "18:00"

      backup_retention_settings {
        retained_backups = 7
      }
    }

    # 월요일 02:00 KST(UTC 일요일 17시)
    maintenance_window {
      day  = 7
      hour = 17
    }
  }

  depends_on = [google_service_networking_connection.private_services]
}

# 앱 계정(백엔드, 수집기)은 비밀번호가 state에 남지 않도록 Terraform 밖에서 만든다(README).
resource "google_sql_database" "app" {
  name     = "database"
  instance = google_sql_database_instance.main.name
}
