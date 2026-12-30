terraform {
  required_version = ">= 1.9"

  required_providers {
    google = {
      source  = "hashicorp/google"
      version = "~> 8.12"
    }
  }

  # 버킷은 Terraform 밖에서 먼저 만든다(README의 부트스트랩).
  backend "gcs" {
    bucket = "y-fin-prod-tfstate"
    prefix = "prod"
  }
}

provider "google" {
  project = var.project_id
  region  = var.region
  zone    = var.zone
}
