terraform {
  required_providers {
    helm = {
      source  = "hashicorp/helm"
      version = "3.3.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = ">= 2.30.0, < 3.0.0"
    }
  }
}

resource "kubernetes_namespace_v1" "models_worker" {
  metadata {
    name = var.workload_identity_namespace
  }
}

module "my-app-workload-identity" {
  source  = "terraform-google-modules/kubernetes-engine/google//modules/workload-identity"
  version = "47.0.0"

  name        = var.workload_identity_k8s_sa_name
  gcp_sa_name = var.workload_identity_gcp_sa_name
  k8s_sa_name = var.workload_identity_k8s_sa_name
  namespace   = var.workload_identity_namespace
  project_id  = var.project_id

  roles = var.workload_identity_project_roles

  depends_on = [kubernetes_namespace_v1.models_worker]
}

data "google_service_account" "jumphost" {
  account_id = var.jumphost_service_account_email
}

resource "kubernetes_cluster_role_binding_v1" "jumphost_cluster_admin" {
  metadata {
    name = "jumphost-sa-cluster-admin"
  }

  subject {
    kind      = "User"
    name      = data.google_service_account.jumphost.unique_id
    api_group = "rbac.authorization.k8s.io"
  }

  role_ref {
    api_group = "rbac.authorization.k8s.io"
    kind      = "ClusterRole"
    name      = "cluster-admin"
  }
}

resource "helm_release" "cert_manager" {
  name             = "cert-manager"
  repository       = "oci://quay.io/jetstack/charts"
  chart            = "cert-manager"
  version          = var.cert_manager_version
  namespace        = "cert-manager"
  create_namespace = true

  wait    = true
  timeout = 300

  set = [
    {
      name  = "installCRDs"
      value = "true"
    },
    {
      name  = "crds.enabled"
      value = "true"
    }
  ]
}

resource "helm_release" "kserve-crd" {
  name       = "kserve-crd"
  repository = "oci://ghcr.io/kserve/charts"
  chart      = "kserve-crd"
  version    = var.kserve_version

  set = []
}

resource "helm_release" "kserve" {
  name             = "kserve"
  repository       = "oci://ghcr.io/kserve/charts"
  chart            = "kserve-resources"
  version          = var.kserve_version
  create_namespace = true

  depends_on = [
    helm_release.cert_manager,
    helm_release.kserve-crd,
  ]

  set = [
    {
      name  = "kserve.controller.deploymentMode"
      value = "Standard"
    },
    {
      name  = "kserve.controller.gateway.disableIngressCreation"
      value = "true"
    }
  ]
}
