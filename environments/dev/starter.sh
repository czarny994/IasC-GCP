#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ID="architect-512415"
REGION="us-central1"
ZONE="us-central1-a"
JUMPHOST_NAME="rocky-free-tier-vm"
GKE_CLUSTER="gke-paoplatform-cluster"
VPC_SUBNET_NAME="platform-subnet"
action=""

usage() {
    echo "Usage: $0 -a (apply) | -d (destroy) | -h (help)"
    exit 0
}

is_socks5_listening() {
    if [[ "$OSTYPE" == "darwin"* ]]; then
        lsof -i :1080 -P -n -sTCP:LISTEN >/dev/null 2>&1
    else
        ss -tln | grep -q ":1080 "
    fi
}

wait_for_socks5_tunnel() {
    until is_socks5_listening; do
        echo "Waiting for the SOCKS5 tunnel (port 1080)... Start it in another terminal tab:"
        echo "gcloud compute ssh ${JUMPHOST_NAME} --zone=${ZONE} --project=${PROJECT_ID} --tunnel-through-iap -- -N -D 1080"
        sleep 10
    done
}

prepare_socks5_for_module() {
    local mod="$1"

    if [[ "$mod" != "sa" && "$mod" != "kubernetes/deeplearning-platform-release" ]]; then
        return 0
    fi

    # if [[ "$action" == "apply" ]]; then
    #     wait_for_socks5_tunnel
    #     return 0
    # fi

    local state_resources k8s_resources
    state_resources="$(terragrunt state list 2>/dev/null || true)"
    k8s_resources="$(grep -E '^(kubernetes_|kubectl_)' <<< "$state_resources" || true)"

    if [[ -z "$k8s_resources" ]]; then
        echo "No Kubernetes resources found in module state $mod — skipping the SOCKS5 tunnel wait."
        return 0
    fi

    if is_socks5_listening; then
        return 0
    fi

    local vm_found=""
    if ! vm_found="$(gcloud compute instances list --filter="name=${JUMPHOST_NAME}" --format="value(name)" --project="$PROJECT_ID" 2>/dev/null)"; then
        echo "Error: Could not check the status of VM ${JUMPHOST_NAME} in GCP."
        return 1
    fi

    # if [[ -n "$vm_found" ]]; then
    #     wait_for_socks5_tunnel
    #     return 0
    # fi

    local gke_found=""
    if ! gke_found="$(gcloud container clusters list --filter="name=${GKE_CLUSTER}" --format="value(name)" --project="$PROJECT_ID" 2>/dev/null)"; then
        echo "Error: Could not check the status of GKE cluster ${GKE_CLUSTER} in GCP."
        return 1
    fi

    if [[ -z "$gke_found" ]]; then
        echo "Warning: Neither VM ${JUMPHOST_NAME} nor GKE cluster ${GKE_CLUSTER} exists — removing orphaned Kubernetes resources from Terraform state for $mod..."
        while IFS= read -r res; do
            [[ -n "$res" ]] && terragrunt state rm "$res"
        done <<< "$k8s_resources"
        return 0
    fi

    echo "Error: Module $mod has Kubernetes resources in state and GKE cluster ${GKE_CLUSTER} still exists, but VM ${JUMPHOST_NAME} does not exist and the SOCKS5 tunnel (port 1080) is not listening."
    echo "Recreate the jumphost ('cd environments/dev/jumphost && terragrunt apply'), start the tunnel on port 1080, or remove the Kubernetes resources from state ('terragrunt state rm ...')."
    return 1
}

check_serverless_addresses_released() {
    local addresses

    if ! addresses="$(gcloud compute addresses list \
        --project="$PROJECT_ID" \
        --regions="$REGION" \
        --filter="purpose=SERVERLESS AND subnetwork:${VPC_SUBNET_NAME}" \
        --format="value(name)")"; then
        echo "Error: Could not check Serverless VPC addresses for subnet ${VPC_SUBNET_NAME}."
        return 1
    fi

    if [[ -z "$addresses" ]]; then
        return 0
    fi

    echo "Error: Cloud Run Direct VPC egress addresses still reserve subnet ${VPC_SUBNET_NAME}:"
    printf '%s\n' "$addresses"
    echo "Google Cloud may retain these addresses for 1-2 hours after Cloud Run resources are deleted."
    echo "The VPC destroy was not started. Re-run this script after Google Cloud releases the addresses."
    return 1
}

while getopts "adh" opt; do
    case "$opt" in
        a) action="apply" ;;
        d) action="destroy" ;;
        h) usage ;;
        *) usage ;;
    esac
done

if [[ -z "$action" ]]; then
    echo "Error: Action flag (-a or -d) is required."
    usage
fi

if [[ "$action" == "apply" ]]; then
    modules=("vpc" "sa" "pubsub" "cloud_run")
elif [[ "$action" == "destroy" ]]; then
    modules=("pubsub" "cloud_run" "sa" "vpc")
fi

for mod in "${modules[@]}"; do
    echo "#################################################################################"
    echo "### Running terragrunt $action on: $mod"
    echo "#################################################################################"

    if [[ "$action" == "destroy" && "$mod" == "vpc" ]]; then
        check_serverless_addresses_released
    fi

    cd "$ROOT/$mod"
    prepare_socks5_for_module "$mod"
    terragrunt "$action" -auto-approve
done