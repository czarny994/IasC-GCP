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
egress addresses still reserve the subnet. It stops immediately and reports
those addresses if they remain; Google Cloud can retain them for 1–2 hours
after Cloud Run resources are deleted. Re-run the script after they are
released.

Authenticate locally with Application Default Credentials (`gcloud auth
application-default login`) and provide Terraform variables such as the project
ID through `TF_VAR_project`.

The existing `bootstrap/` Terraform configuration creates the state bucket and
continues to use its local state. Migrate its state to GCS separately after
confirming the bucket exists; do not point the bucket-creation bootstrap at a
bucket backend before the bucket is available.