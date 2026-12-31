resource "google_compute_network" "main" {
  name                    = "fin-vpc"
  auto_create_subnetworks = false
}

resource "google_compute_subnetwork" "main" {
  name                     = "fin-subnet"
  region                   = var.region
  network                  = google_compute_network.main.id
  ip_cidr_range            = "10.10.0.0/24"
  private_ip_google_access = true
}

# Cloud SQL Private IP용 Private Services Access 대역
resource "google_compute_global_address" "private_services" {
  name          = "fin-private-services"
  purpose       = "VPC_PEERING"
  address_type  = "INTERNAL"
  prefix_length = 20
  network       = google_compute_network.main.id
}

resource "google_service_networking_connection" "private_services" {
  network                 = google_compute_network.main.id
  service                 = "servicenetworking.googleapis.com"
  reserved_peering_ranges = [google_compute_global_address.private_services.name]
}

resource "google_compute_firewall" "allow_web" {
  name          = "allow-web"
  network       = google_compute_network.main.id
  direction     = "INGRESS"
  source_ranges = ["0.0.0.0/0"]
  target_tags   = ["web"]

  allow {
    protocol = "tcp"
    ports    = ["80", "443"]
  }
}

# SSH는 IAP 프록시 대역에서만 받는다. IAM(IAP)과 OS Login을 모두 통과해야 접속된다.
resource "google_compute_firewall" "allow_ssh_from_iap" {
  name          = "allow-ssh-from-iap"
  network       = google_compute_network.main.id
  direction     = "INGRESS"
  source_ranges = ["35.235.240.0/20"]
  target_tags   = ["iap-ssh"]

  allow {
    protocol = "tcp"
    ports    = ["22"]
  }
}

# api.y-fin.com A 레코드가 가리키는 고정 IP
resource "google_compute_address" "api" {
  name   = "fin-api-ip"
  region = var.region
}
