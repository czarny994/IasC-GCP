#!/bin/bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ID="architect-512415"
REGION="us-central1"
ZONE="us-central1-a"
GKE_CLUSTER_NAME="gke-platform-cluster"
JUMPHOST_NAME="rocky-jump-host"
VPC_SUBNET_NAME="platform-subnet"
WORKLOAD_IDENTITY_POOL_ID="github-actions"
WORKLOAD_IDENTITY_PROVIDER_ID="github"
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

is_gke_api_reachable_through_socks5() {
    local endpoint="$1"
    local http_code

    http_code="$(curl --silent --insecure \
        --socks5-hostname 127.0.0.1:1080 \
        --connect-timeout 3 \
        --max-time 5 \
        --output /dev/null \
        --write-out '%{http_code}' \
        "https://${endpoint}/version")" || return 1

    [[ "$http_code" =~ ^[1-5][0-9][0-9]$ ]]
}

wait_for_socks5_tunnel() {
    local endpoint elapsed=0 timeout=300

    if ! endpoint="$(gcloud container clusters describe "$GKE_CLUSTER_NAME" \
        --project="$PROJECT_ID" \
        --zone="$ZONE" \
        --format="value(endpoint)")"; then
        echo "Error: Could not get the GKE control plane endpoint for ${GKE_CLUSTER_NAME}."
        return 1
    fi
    if [[ -z "$endpoint" ]]; then
        echo "Error: GKE control plane endpoint for ${GKE_CLUSTER_NAME} is empty."
        return 1
    fi

    if is_socks5_listening; then
        echo "Waiting for SOCKS5 port 1080 to reach the GKE API at ${endpoint}..."
    else
        echo "Waiting for the SOCKS5 tunnel to reach the GKE API at ${endpoint}."
        echo "Start it in another terminal:"
        echo "gcloud compute ssh ${JUMPHOST_NAME} --zone=${ZONE} --project=${PROJECT_ID} --tunnel-through-iap -- -N -D 1080"
    fi

    while (( elapsed < timeout )); do
        if is_socks5_listening && is_gke_api_reachable_through_socks5 "$endpoint"; then
            echo "SOCKS5 tunnel can reach the GKE API."
            return 0
        fi
        sleep 2
        elapsed=$((elapsed + 2))
    done

    echo "Error: SOCKS5 tunnel did not reach the GKE API after ${timeout} seconds."
    echo "Check the SSH/IAP connection and verify port 1080 is not occupied by a stale tunnel."
    return 1
}

wait_for_serverless_addresses_released() {
    local addresses

    if ! addresses="$(gcloud compute addresses list \
        --project="$PROJECT_ID" \
        --regions="$REGION" \
        --filter="purpose=SERVERLESS AND subnetwork:${VPC_SUBNET_NAME}" \
        --format="value(name)")"; then
        echo "Error: Could not check Serverless VPC addresses for subnet ${VPC_SUBNET_NAME}."
        return 2
    fi

    if [[ -z "$addresses" ]]; then
        return 0
    fi

    echo "Cloud Run Direct VPC egress addresses still reserve subnet ${VPC_SUBNET_NAME}:"
    printf '%s\n' "$addresses"
    echo "Google Cloud may retain these addresses for 1-2 hours after Cloud Run resources are deleted."
    echo "The VPC will be left intact; re-run this script after the addresses are released."
    return 1
}

restore_deleted_workload_identity() {
    local pools pool_state providers provider_state attempt

    if ! pools="$(gcloud iam workload-identity-pools list \
        --location=global \
        --project="$PROJECT_ID" \
        --show-deleted \
        --format="value(name,state)")"; then
        echo "Error: Could not check Workload Identity pool ${WORKLOAD_IDENTITY_POOL_ID}."
        return 1
    fi
    pool_state="$(awk -v suffix="/workloadIdentityPools/${WORKLOAD_IDENTITY_POOL_ID}" \
        'index($1, suffix) == length($1) - length(suffix) + 1 { print $2; exit }' <<< "$pools")"

    if [[ -z "$pool_state" ]]; then
        echo "Error: Workload Identity pool ${WORKLOAD_IDENTITY_POOL_ID} was not found."
        return 1
    fi
    if [[ "$pool_state" == "DELETED" ]]; then
        echo "Restoring soft-deleted Workload Identity pool ${WORKLOAD_IDENTITY_POOL_ID}..."
        gcloud iam workload-identity-pools undelete "$WORKLOAD_IDENTITY_POOL_ID" \
            --location=global \
            --project="$PROJECT_ID"

        for ((attempt = 0; attempt < 12; attempt++)); do
            pools="$(gcloud iam workload-identity-pools list \
                --location=global \
                --project="$PROJECT_ID" \
                --show-deleted \
                --format="value(name,state)")"
            pool_state="$(awk -v suffix="/workloadIdentityPools/${WORKLOAD_IDENTITY_POOL_ID}" \
                'index($1, suffix) == length($1) - length(suffix) + 1 { print $2; exit }' <<< "$pools")"
            [[ "$pool_state" == "ACTIVE" ]] && break
            sleep 5
        done
    fi
    if [[ "$pool_state" != "ACTIVE" ]]; then
        echo "Error: Workload Identity pool ${WORKLOAD_IDENTITY_POOL_ID} did not become active."
        return 1
    fi

    if ! providers="$(gcloud iam workload-identity-pools providers list \
        --workload-identity-pool="$WORKLOAD_IDENTITY_POOL_ID" \
        --location=global \
        --project="$PROJECT_ID" \
        --show-deleted \
        --format="value(name,state)")"; then
        echo "Error: Could not check Workload Identity provider ${WORKLOAD_IDENTITY_PROVIDER_ID}."
        return 1
    fi
    provider_state="$(awk -v suffix="/providers/${WORKLOAD_IDENTITY_PROVIDER_ID}" \
        'index($1, suffix) == length($1) - length(suffix) + 1 { print $2; exit }' <<< "$providers")"

    if [[ -z "$provider_state" ]]; then
        echo "Error: Workload Identity provider ${WORKLOAD_IDENTITY_PROVIDER_ID} was not found."
        return 1
    fi
    if [[ "$provider_state" == "DELETED" ]]; then
        echo "Restoring soft-deleted Workload Identity provider ${WORKLOAD_IDENTITY_PROVIDER_ID}..."
        gcloud iam workload-identity-pools providers undelete "$WORKLOAD_IDENTITY_PROVIDER_ID" \
            --workload-identity-pool="$WORKLOAD_IDENTITY_POOL_ID" \
            --location=global \
            --project="$PROJECT_ID"

        for ((attempt = 0; attempt < 12; attempt++)); do
            providers="$(gcloud iam workload-identity-pools providers list \
                --workload-identity-pool="$WORKLOAD_IDENTITY_POOL_ID" \
                --location=global \
                --project="$PROJECT_ID" \
                --show-deleted \
                --format="value(name,state)")"
            provider_state="$(awk -v suffix="/providers/${WORKLOAD_IDENTITY_PROVIDER_ID}" \
                'index($1, suffix) == length($1) - length(suffix) + 1 { print $2; exit }' <<< "$providers")"
            [[ "$provider_state" == "ACTIVE" ]] && break
            sleep 5
        done
    fi
    if [[ "$provider_state" != "ACTIVE" ]]; then
        echo "Error: Workload Identity provider ${WORKLOAD_IDENTITY_PROVIDER_ID} did not become active."
        return 1
    fi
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
    modules=("vpc" "sa" "pubsub" "cloud_run" "jumphost" "gke" "kubernetes/helm")
elif [[ "$action" == "destroy" ]]; then
    modules=("gke" "jumphost" "pubsub" "cloud_run" "sa" "vpc")
fi

for mod in "${modules[@]}"; do
    echo "#################################################################################"
    echo "### Running terragrunt $action on: $mod"
    echo "#################################################################################"

    if [[ "$action" == "destroy" && "$mod" == "vpc" ]]; then
        if wait_for_serverless_addresses_released; then
            :
        else
            check_status=$?
            if [[ "$check_status" -eq 1 ]]; then
                echo "Skipping VPC destroy; all other modules have been destroyed."
                break
            fi
            exit "$check_status"
        fi
    fi

    if [[ "$action" == "apply" && "$mod" == "sa" ]]; then
        restore_deleted_workload_identity
    fi

    if [[ "$mod" == "kubernetes/helm" ]]; then
        wait_for_socks5_tunnel
    fi

    cd "$ROOT/$mod"
    terragrunt "$action" -auto-approve
done