# GitHub Environment prod의 Variables에 넣는 값
output "gcp_wif_provider" {
  description = "GCP_WIF_PROVIDER (Fin-BE, Fin-API 공통)"
  value       = google_iam_workload_identity_pool_provider.github.name
}

output "gcp_service_accounts" {
  description = "GCP_SERVICE_ACCOUNT (deploy는 Fin-BE, collect는 Fin-API)"
  value       = { for key, account in google_service_account.github : key => account.email }
}

output "gce_instance" {
  description = "GCE_INSTANCE"
  value       = google_compute_instance.api.name
}

output "gce_zone" {
  description = "GCE_ZONE"
  value       = google_compute_instance.api.zone
}

output "api_ip" {
  description = "api.y-fin.com A 레코드 값"
  value       = google_compute_address.api.address
}

output "sql_connection_name" {
  description = "Cloud SQL Auth Proxy 연결 대상"
  value       = google_sql_database_instance.main.connection_name
}
