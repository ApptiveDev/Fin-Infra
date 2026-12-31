resource "google_compute_instance" "api" {
  name         = "fin-api"
  machine_type = "e2-small"
  zone         = var.zone
  tags         = ["web", "iap-ssh"]

  # 사양을 바꿀 때 Terraform이 VM을 멈췄다가 다시 켤 수 있게 한다.
  allow_stopping_for_update = true

  boot_disk {
    initialize_params {
      image = "ubuntu-os-cloud/ubuntu-minimal-2604-lts-amd64"
      size  = 20
      # dev의 첫 요청 지연은 pd-standard 위 swap 때문이었다.
      type = "pd-balanced"
    }
  }

  network_interface {
    subnetwork = google_compute_subnetwork.main.id

    access_config {
      nat_ip = google_compute_address.api.address
    }
  }

  service_account {
    email  = google_service_account.vm.email
    scopes = ["cloud-platform"]
  }

  shielded_instance_config {
    enable_secure_boot = true
  }

  metadata = {
    enable-oslogin = "TRUE"
    # metadata_startup_script와 달리 바꿔도 VM을 다시 만들지 않는다.
    startup-script = file("${path.module}/startup.sh")
  }
}
