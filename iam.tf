locals {
  # ApptiveDev 조직의 숫자 ID. 조직 이름이 바뀌거나 같은 이름을 다른 곳에서 가져가도 통과하지 못하게 이름 대신 쓴다.
  github_owner_id = "98700183"

  # 저장소별 GitHub Actions 계정. Environment prod를 지정한 잡만 쓸 수 있다.
  github_accounts = {
    deploy = {
      repo = "ApptiveDev/Fin-BE"
      # remote-deploy.sh가 sudo docker를 쓴다.
      os_login_role = "roles/compute.osAdminLogin"
    }
    collect = {
      repo = "ApptiveDev/Fin-API"
      # DB 터널만 열므로 sudo가 없는 일반 로그인
      os_login_role = "roles/compute.osLogin"
    }
  }
}

# VM에 붙는 계정. Cloud SQL Auth Proxy가 이 계정으로 DB에 연결한다.
resource "google_service_account" "vm" {
  account_id   = "fin-vm"
  display_name = "운영 VM (Cloud SQL Auth Proxy)"
}

resource "google_project_iam_member" "vm_sql_client" {
  project = var.project_id
  role    = "roles/cloudsql.client"
  member  = google_service_account.vm.member
}

resource "google_iam_workload_identity_pool" "github" {
  workload_identity_pool_id = "github"
  display_name              = "GitHub Actions"
}

resource "google_iam_workload_identity_pool_provider" "github" {
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = "github"
  display_name                       = "GitHub Actions OIDC"

  attribute_mapping = {
    "google.subject"       = "assertion.sub"
    "attribute.repository" = "assertion.repository"
  }
  attribute_condition = "assertion.repository_owner_id == '${local.github_owner_id}'"

  oidc {
    issuer_uri = "https://token.actions.githubusercontent.com"
  }
}

resource "google_service_account" "github" {
  for_each = local.github_accounts

  account_id   = "github-${each.key}"
  display_name = "GitHub Actions ${each.value.repo}"
}

# Environment를 지정한 잡의 sub는 repo:<owner>/<repo>:environment:<name> 형식이다.
# prod Environment는 GitHub에서 배포 브랜치를 release로 제한한다.
resource "google_service_account_iam_member" "github_wif" {
  for_each = local.github_accounts

  service_account_id = google_service_account.github[each.key].name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principal://iam.googleapis.com/${google_iam_workload_identity_pool.github.name}/subject/repo:${each.value.repo}:environment:prod"
}

# gcloud compute ssh --tunnel-through-iap에 필요한 권한. dev와 같은 구성이다.
resource "google_project_iam_member" "github_iap_tunnel" {
  for_each = local.github_accounts

  project = var.project_id
  role    = "roles/iap.tunnelResourceAccessor"
  member  = google_service_account.github[each.key].member
}

resource "google_project_iam_member" "github_compute_viewer" {
  for_each = local.github_accounts

  project = var.project_id
  role    = "roles/compute.viewer"
  member  = google_service_account.github[each.key].member
}

# 서비스 계정이 붙은 VM에 OS Login으로 들어가려면 그 계정의 serviceAccountUser가 필요하다.
resource "google_service_account_iam_member" "github_vm_user" {
  for_each = local.github_accounts

  service_account_id = google_service_account.vm.name
  role               = "roles/iam.serviceAccountUser"
  member             = google_service_account.github[each.key].member
}

resource "google_compute_instance_iam_member" "github_os_login" {
  for_each = local.github_accounts

  instance_name = google_compute_instance.api.name
  zone          = var.zone
  role          = each.value.os_login_role
  member        = google_service_account.github[each.key].member
}
