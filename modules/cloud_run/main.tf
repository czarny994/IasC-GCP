resource "google_service_account" "cloud_run_service_account" {
  project      = var.project_id
  account_id   = "cloud-run-service-account"
  display_name = "Cloud Run Service Account"
}

resource "google_project_iam_member" "cloud_run_roles" {
  for_each = toset([
    "roles/aiplatform.user",
    "roles/pubsub.publisher",
    "roles/modelarmor.user",
  ])
  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.cloud_run_service_account.email}"
}

resource "google_cloudbuildv2_connection" "github_connection" {
  project  = var.project_id
  location = var.region
  name     = "github-conn"

  github_config {
    app_installation_id = var.github_app_installation_id
    authorizer_credential {
      oauth_token_secret_version = var.github_token_secret_version
    }
  }
}

resource "google_cloudbuildv2_repository" "application" {
  project           = var.project_id
  location          = var.region
  name              = var.github_repo_name
  parent_connection = google_cloudbuildv2_connection.github_connection.name
  remote_uri        = var.github_repo_uri
}

resource "google_artifact_registry_repository" "container_images" {
  project       = var.project_id
  location      = var.region
  repository_id = var.artifact_registry_repository_id
  format        = "DOCKER"
  description   = "Container images built from the GitHub application repository"
}

resource "google_service_account" "cloud_build_image_builder" {
  project      = var.project_id
  account_id   = "cloud-build-image-builder"
  display_name = "Cloud Build Image Builder"
}

resource "google_artifact_registry_repository_iam_member" "cloudbuild_writer" {
  project    = var.project_id
  location   = google_artifact_registry_repository.container_images.location
  repository = google_artifact_registry_repository.container_images.repository_id
  role       = "roles/artifactregistry.writer"
  member     = "serviceAccount:${google_service_account.cloud_build_image_builder.email}"
}

resource "google_project_iam_member" "cloudbuild_logging_writer" {
  project = var.project_id
  role    = "roles/logging.logWriter"
  member  = "serviceAccount:${google_service_account.cloud_build_image_builder.email}"
}

resource "google_project_iam_member" "cloudbuild_source_reader" {
  project = var.project_id
  role    = "roles/storage.objectViewer"
  member  = "serviceAccount:${google_service_account.cloud_build_image_builder.email}"
}

resource "google_cloudbuild_trigger" "build_image" {
  project         = var.project_id
  location        = var.region
  name            = "build-on-main"
  service_account = google_service_account.cloud_build_image_builder.name

  repository_event_config {
    repository = google_cloudbuildv2_repository.application.id
    push {
      branch = "^main$"
    }
  }

  build {
    step {
      name = "gcr.io/cloud-builders/docker"
      args = ["build", "--tag", var.image_tag, "."]
    }

    images = [var.image_tag]

    options {
      logging = "CLOUD_LOGGING_ONLY"
    }
  }

  depends_on = [
    google_artifact_registry_repository_iam_member.cloudbuild_writer,
    google_project_iam_member.cloudbuild_logging_writer,
    google_project_iam_member.cloudbuild_source_reader,
  ]
}

resource "terraform_data" "initial_image_build" {
  count = var.deploy_cloud_run ? 1 : 0

  triggers_replace = [
    google_cloudbuild_trigger.build_image.id,
    var.image_tag,
  ]

  provisioner "local-exec" {
    command = <<-EOT
      set -eu
      started_at="$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
      gcloud builds triggers run "${google_cloudbuild_trigger.build_image.name}" \
        --project="${var.project_id}" \
        --region="${var.region}" \
        --branch=main \
        --quiet

      build_id=""
      attempt=0
      while [ -z "$build_id" ] && [ "$attempt" -lt 30 ]; do
        build_id="$(gcloud builds list \
          --project="${var.project_id}" \
          --region="${var.region}" \
          --filter="buildTriggerId=${google_cloudbuild_trigger.build_image.trigger_id} AND createTime>$started_at" \
          --limit=1 \
          --sort-by='~createTime' \
          --format='value(id)')"
        attempt=$((attempt + 1))
        if [ -z "$build_id" ]; then
          sleep 2
        fi
      done
      if [ -z "$build_id" ]; then
        echo "Could not find the Cloud Build started by the Terraform trigger run" >&2
        exit 1
      fi

      gcloud builds log "$build_id" \
        --project="${var.project_id}" \
        --region="${var.region}" \
        --stream

      build_status="$(gcloud builds describe "$build_id" \
        --project="${var.project_id}" \
        --region="${var.region}" \
        --format='value(status)')"
      if [ "$build_status" != "SUCCESS" ]; then
        echo "Cloud Build $build_id completed with status: $build_status" >&2
        exit 1
      fi
    EOT
  }

  depends_on = [google_cloudbuild_trigger.build_image]
}

data "google_artifact_registry_docker_image" "application" {
  count = var.deploy_cloud_run ? 1 : 0

  project       = var.project_id
  location      = var.region
  repository_id = var.artifact_registry_repository_id
  image_name    = element(split("/", var.image_tag), length(split("/", var.image_tag)) - 1)

  depends_on = [terraform_data.initial_image_build]
}

resource "google_cloud_run_v2_service" "cloud_run_service" {
  count               = var.deploy_cloud_run ? 1 : 0
  name                = "cloud-run-service"
  project             = var.project_id
  location            = var.region
  deletion_protection = false

  template {
    service_account                  = google_service_account.cloud_run_service_account.email
    max_instance_request_concurrency = 80
    execution_environment            = "EXECUTION_ENVIRONMENT_GEN2"

    vpc_access {
      network_interfaces {
        network    = var.vpc             # or self_link / id
        subnetwork = var.vpc_subnet_name # or self_link / id
        # Optional: network tags for firewall rules targeting Cloud Run egress
        tags = ["cloud-run-egress"]
      }

      # Route only private RFC 1918 traffic through VPC (recommended),
      # or set to "ALL_TRAFFIC" if external calls must go through Cloud NAT
      egress = "PRIVATE_RANGES_ONLY"
    }

    scaling {
      min_instance_count = 0 # Scales to zero when idle
      max_instance_count = 2
    }

    containers {
      image = data.google_artifact_registry_docker_image.application[0].self_link
      env {
        name  = "GCP_PROJECT_ID"
        value = var.project_id
      }
      env {
        name  = "GOOGLE_CLOUD_PROJECT"
        value = var.project_id
      }
      env {
        name  = "PUBSUB_TOPIC_ID"
        value = var.pubsub_topic_id
      }
      resources {
        limits = {
          cpu    = "1"
          memory = "512Mi"
        }
        cpu_idle = true
      }
    }
  }

  depends_on = [
    google_artifact_registry_repository.container_images,
    google_project_iam_member.cloud_run_roles,
  ]
}
