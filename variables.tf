variable "project_id" {
  description = "운영 GCP 프로젝트 ID"
  type        = string
}

variable "region" {
  description = "서울 리전"
  type        = string
  default     = "asia-northeast3"
}

variable "zone" {
  description = "VM과 Cloud SQL을 둘 존"
  type        = string
  default     = "asia-northeast3-a"
}
