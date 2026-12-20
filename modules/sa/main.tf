data "google_project" "current" {
  project_id = var.project_id
}

# ----------------------------- SA for Github Action -----------------------------
resource "google_service_account" "githubaction" {
  project      = var.project_id
  account_id   = var.githubaction
  display_name = "Service Account for Github Action"
}

resource "google_project_iam_member" "service_account_roles" {
  for_each = var.roles

  project = var.project_id
  role    = each.value
  member  = "serviceAccount:${google_service_account.githubaction.email}"
}

import {
  to = google_iam_workload_identity_pool.github
  id = "projects/${var.project_id}/locations/global/workloadIdentityPools/${var.workload_identity_pool_id}"
}

resource "google_iam_workload_identity_pool" "github" {
  project                   = var.project_id
  workload_identity_pool_id = var.workload_identity_pool_id
  display_name              = "GitHub Actions"
  deletion_policy           = "ABANDON"
}

import {
  to = google_iam_workload_identity_pool_provider.github
  id = "projects/${var.project_id}/locations/global/workloadIdentityPools/${var.workload_identity_pool_id}/providers/${var.workload_identity_provider_id}"
}

# ----------------------------- Workload Identity Provider for Github Action -----------------------------
resource "google_iam_workload_identity_pool_provider" "github" {
  project                            = var.project_id
  workload_identity_pool_id          = google_iam_workload_identity_pool.github.workload_identity_pool_id
  workload_identity_pool_provider_id = var.workload_identity_provider_id
  display_name                       = "GitHub Actions"
  attribute_condition                = "assertion.repository == '${var.github_repository}'"
  deletion_policy                    = "ABANDON"

  attribute_mapping = {
    "google.subject"       = "assertion.sub"
    "attribute.actor"      = "assertion.actor"
    "attribute.aud"        = "assertion.aud"
    "attribute.repository" = "assertion.repository"
  }

  oidc {
    issuer_uri = var.workload_identity_issuer_uri
  }
}

resource "google_service_account_iam_member" "github_workload_identity_user" {
  service_account_id = google_service_account.githubaction.name
  role               = "roles/iam.workloadIdentityUser"
  member             = "principalSet://iam.googleapis.com/projects/${data.google_project.current.number}/locations/global/workloadIdentityPools/${google_iam_workload_identity_pool.github.workload_identity_pool_id}/attribute.repository/${var.github_repository}"
}

# ----------------------------- SA for Jumphost -----------------------------
resource "google_service_account" "jumphost" {
  project      = var.project_id
  account_id   = var.jumphost_service_account_id
  display_name = "Service Account for Jumphost"
}

resource "google_project_iam_member" "jumphost_gke_cluster_viewer" {
  project = var.project_id
  role    = "roles/container.clusterViewer"
  member  = "serviceAccount:${google_service_account.jumphost.email}"
}

# ----------------------------- SA for GKE -----------------------------
resource "google_service_account" "gke" {
  project      = var.project_id
  account_id   = var.gke_service_account_id
  display_name = "Service Account for GKE"
}

resource "google_project_iam_member" "gke_service_account_roles" {
  project = var.project_id
  role    = "roles/container.defaultNodeServiceAccount"
  member  = "serviceAccount:${google_service_account.gke.email}"
}
