#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
check_prereqs

kind delete cluster --name "$CLUSTER_NAME"
log "Cluster '$CLUSTER_NAME' geloescht"
