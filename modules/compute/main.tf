data "google_compute_image" "rocky" {
  family  = "rocky-linux-9"
  project = "rocky-linux-cloud"
}

resource "google_compute_instance" "jump_host" {
  project                   = var.project
  name                      = var.instance_name
  machine_type              = var.vm_type
  zone                      = var.zone
  tags                      = var.network_tags
  allow_stopping_for_update = true

  boot_disk {
    initialize_params {
      image = data.google_compute_image.rocky.self_link
      size  = var.bootdisk_size
      type  = var.bootdisk_type
    }
  }

  network_interface {
    network            = var.network
    subnetwork         = var.subnetwork
    subnetwork_project = var.project
    access_config {}
  }

  service_account {
    email  = var.service_account_email
    scopes = ["https://www.googleapis.com/auth/cloud-platform"]
  }

  metadata = {
    enable-oslogin = "TRUE"
    startup-script = <<-EOF
          #!/bin/bash
          set -euo pipefail

          cat > /etc/yum.repos.d/google-cloud-sdk.repo <<'REPO'
          [google-cloud-cli]
          name=Google Cloud CLI
          baseurl=https://packages.cloud.google.com/yum/repos/cloud-sdk-el9-x86_64
          enabled=1
          gpgcheck=1
          repo_gpgcheck=0
          gpgkey=https://packages.cloud.google.com/yum/doc/rpm-package-key.gpg
          REPO
          dnf install -y google-cloud-cli google-cloud-cli-gke-gcloud-auth-plugin

          VERSION=$(curl -s https://storage.googleapis.com/kubernetes-release/release/stable.txt)
          curl -sSLO "https://storage.googleapis.com/kubernetes-release/release/$VERSION/bin/linux/amd64/kubectl"
          chmod +x kubectl
          mv kubectl /usr/local/bin/

          mkdir -p /etc/bash_completion.d
          kubectl completion bash | sudo tee /etc/bash_completion.d/kubectl > /dev/null
          cat << 'INNER_EOF' > /etc/profile.d/99-kubectl-alias.sh
          alias k=kubectl
          complete -o default -F __start_kubectl k
          INNER_EOF
          chmod +x /etc/profile.d/99-kubectl-alias.sh
          dnf install google-cloud-cli-gke-gcloud-auth-plugin
        EOF
  }
}