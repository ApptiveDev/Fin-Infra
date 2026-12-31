# Fin-Infra

Y-Fin. 운영(prod) 인프라를 관리하는 Terraform 코드입니다. 설계와 전환 순서는 Fin-BE의 [운영 배포 계획](https://github.com/ApptiveDev/Fin-BE/blob/main/docs/implementation/prod-deployment-plan.md)을 따릅니다. dev 서버는 여기서 관리하지 않습니다.

## 관리 범위

| Terraform이 관리 | 파일 |
| --- | --- |
| VPC, 서브넷, Private Services Access, 방화벽(80·443 전체, 22는 IAP 대역만), 고정 IP | `network.tf` |
| VM 계정, GitHub OIDC(WIF), Fin-BE 배포 계정, Fin-API 수집 계정 | `iam.tf` |
| e2-small VM(Ubuntu 26.04 LTS, Docker·certbot·zram은 `startup.sh`) | `compute.tf` |
| Cloud SQL PostgreSQL 16(Private IP, 백업·PITR, 삭제 방지)과 DB `database` | `sql.tf` |

Terraform 밖에서 하는 일은 다음과 같습니다.

- 프로젝트, 결제 연결, API 사용 설정, state 버킷, 예산 알림 → 아래 부트스트랩
- DB 앱 계정 → 비밀번호가 state에 남지 않도록 gcloud로 만듭니다.
- 앱 배포(Compose, 이미지)와 스키마 → Fin-BE의 Deploy 워크플로와 Flyway
- 인증서 → VM에서 certbot

## 부트스트랩 (한 번만)

PowerShell 기준 실행 기록입니다.

```powershell
$P = "y-fin-prod"
gcloud projects create $P --name "Y-Fin prod"
gcloud billing projects link $P --billing-account <결제 계정 ID>
gcloud services enable compute.googleapis.com sqladmin.googleapis.com servicenetworking.googleapis.com `
  iam.googleapis.com iamcredentials.googleapis.com sts.googleapis.com iap.googleapis.com `
  cloudresourcemanager.googleapis.com billingbudgets.googleapis.com --project $P

# Compute API를 켜면 생기는 default 네트워크(0.0.0.0/0 SSH·RDP 허용 규칙 포함)를 지웁니다.
gcloud compute firewall-rules delete default-allow-ssh default-allow-rdp default-allow-icmp default-allow-internal --project $P --quiet
gcloud compute networks delete default --project $P --quiet

# state 버킷입니다. 공개를 차단하고 버전 관리를 켭니다. 배포·수집 계정에는 권한을 주지 않습니다.
gcloud storage buckets create gs://$P-tfstate --project $P --location asia-northeast3 `
  --uniform-bucket-level-access --public-access-prevention
gcloud storage buckets update gs://$P-tfstate --versioning

gcloud billing budgets create --billing-account <결제 계정 ID> --display-name "Y-Fin prod" `
  --budget-amount 100000KRW --filter-projects projects/$P `
  --threshold-rule percent=0.5 --threshold-rule percent=0.9 --threshold-rule percent=1.0
```

## 변경 절차

1. 브랜치에서 `.tf`를 고치고 PR을 엽니다. CI(`terraform-check.yml`)는 인증 없이 fmt와 validate만 실행합니다.
2. 리뷰어는 코드를 봅니다. plan 출력은 리소스 ID와 설정이 드러나므로 PR 댓글이나 공개 로그에 붙이지 않습니다.
3. 머지 후 권한 있는 사람이 로컬에서 적용합니다.

```powershell
gcloud auth application-default login
Copy-Item terraform.tfvars.example terraform.tfvars   # 처음 한 번
terraform init
terraform plan -out tfplan
terraform apply tfplan
```

`tfplan`, `terraform.tfvars`, `.terraform/`은 커밋하지 않습니다(`.gitignore`).

## 적용 후 할 일

DB 앱 계정을 만듭니다. 비밀번호는 프롬프트로 입력하고, 각 저장소의 Environment `prod` 시크릿 `POSTGRES_PASSWORD`에만 넣습니다.

```powershell
gcloud sql users create fin_backend --instance fin-postgres --project y-fin-prod --prompt-for-password
gcloud sql users create fin_collector --instance fin-postgres --project y-fin-prod --prompt-for-password
```

권한 부여(백엔드는 Flyway로 스키마 소유, 수집기는 상품·캘린더·배치 메타데이터 쓰기)는 Fin-BE와 Fin-API의 Compose와 수집 워크플로를 바꿀 때 함께 정합니다.

`terraform output`의 값을 GitHub Environment `prod` Variables에 넣습니다.

| output | 변수 | 저장소 |
| --- | --- | --- |
| `gcp_wif_provider` | `GCP_WIF_PROVIDER` | Fin-BE, Fin-API |
| `gcp_service_accounts.deploy` | `GCP_SERVICE_ACCOUNT` | Fin-BE |
| `gcp_service_accounts.collect` | `GCP_SERVICE_ACCOUNT` | Fin-API |
| `gce_instance`, `gce_zone` | `GCE_INSTANCE`, `GCE_ZONE` | Fin-BE, Fin-API |
| `api_ip` | DNS `api` A 레코드 | - |

WIF는 `repo:ApptiveDev/<저장소>:environment:prod` 주체만 받습니다. 그래서 Environment `prod`의 배포 브랜치 제한이 운영 계정을 쓸 수 있는 브랜치를 정합니다.

- Fin-BE, Fin-API 모두 `release`만 허용합니다.
- Fin-API의 예약 실행은 기본 브랜치(main)에서 돌기 때문에, 운영 수집은 `release` 브랜치 실행을 따로 띄웁니다(Fin-API#28). 수동 승인을 걸면 예약 수집이 멈추므로 승인자는 두지 않습니다.
