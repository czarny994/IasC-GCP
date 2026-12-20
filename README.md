# IasC-GCP

## Terragrunt remote state

Future Terragrunt units should include the repository-level `root.hcl`. It
configures the GCS backend to use `architect-512415-platform-tfstate` and gives
each unit a state prefix based on its directory.

Create a `terragrunt.hcl` inside each unit directory:

```hcl
include "root" {
  path = find_in_parent_folders("root.hcl")
}

terraform {
  source = "../../../modules/example"
}
```

Run Terragrunt from that unit directory, for example:

```sh
terragrunt init
terragrunt plan
```

## Infrastructure teardown

Destroy the development environment through the orchestrator so dependent
modules are removed in the correct order:

```sh
cd environments/dev
./starter.sh -d
```

Before starting the VPC destroy, the script checks whether Cloud Run Direct VPC
egress addresses still reserve the subnet. If they do, it reports their names,
leaves the VPC intact, and exits successfully; re-run it after Google Cloud
releases them.

The Workload Identity pool and provider are retained during destroy to preserve
their stable GitHub Actions identity and avoid Google Cloud's soft-delete name
reservation. On apply, `starter.sh` restores them if a previous destroy
soft-deleted them; Terraform then imports and manages them with the `ABANDON`
deletion policy.

Authenticate locally with Application Default Credentials (`gcloud auth
application-default login`) and provide Terraform variables such as the project
ID through `TF_VAR_project`.

## Cloud Run image lifecycle

When `deploy_cloud_run` is enabled, the Cloud Run unit uses Terraform to run the
Cloud Build trigger for the `main` branch on its first apply. The apply waits
for the build to finish, resolves the pushed image tag to its immutable digest,
then creates or updates the Cloud Run service. This requires the `gcloud` CLI
to be installed and authenticated with permission to run Cloud Build triggers.

The trigger also builds images after later pushes to `main`. Run `terragrunt
apply` for the Cloud Run unit after a build completes to update the service to
the new image digest.

The existing `bootstrap/` Terraform configuration creates the state bucket and
continues to use its local state. Migrate its state to GCS separately after
confirming the bucket exists; do not point the bucket-creation bootstrap at a
bucket backend before the bucket is available.

The `kubernetes/helm` unit uses the GKE private endpoint through a local SOCKS5
tunnel. Before applying that unit, `starter.sh` verifies the tunnel can reach
the GKE API through the proxy, for up to five minutes, and prints the command
to start the tunnel through the `rocky-jump-host` VM if needed. Environment
teardown skips the Helm unit,
destroys GKE first, and then removes the remaining infrastructure without
waiting for the tunnel; Kubernetes resources are removed with the cluster. The
Helm Terraform state is retained and will reconcile the missing releases on a
later apply after GKE is recreated.

The jump host uses its dedicated `jumphost-sa` identity. IAM grants it
`roles/container.clusterViewer` so it can authenticate to GKE; a Kubernetes
`ClusterRoleBinding` grants that identity `cluster-admin` inside the cluster.
The binding uses the service account's numeric Google ID, which is the identity
GKE reports to Kubernetes. This keeps GKE infrastructure permissions out of
the service account. The VM startup script installs the Google Cloud CLI and
GKE auth plugin so `kubectl` can use the attached service account. The local
Helm Terraform provider continues to use the local Google credentials and
SOCKS5 tunnel.

The GKE node pool uses a separate `gke-service-account`, created by the SA
module and granted `roles/container.defaultNodeServiceAccount`. Terragrunt
passes its email to the GKE module, which attaches it to the node pool. This
identity is for GKE node system tasks; workloads should use Workload Identity
Federation for GKE instead.

The models worker uses the `modelsworker` Kubernetes service account in the
`dpc` namespace, federated to the `gsa-models-worker` IAM service account by
the GKE Workload Identity module. The module creates the
`roles/iam.workloadIdentityUser` binding; `roles/pubsub.subscriber` is granted
at project scope. The `pubsub` module creates the
`gke-subscription-requirements-coverage-jobs` pull subscription on the
`requirements-coverage-jobs` topic for the worker to consume messages.