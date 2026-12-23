#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
check_prereqs

if [ "$GIT_SOURCE" = "local" ]; then
  [ -d "$LOCAL_REPO_HOST_PATH/.git" ] || die "LOCAL_REPO_HOST_PATH ('$LOCAL_REPO_HOST_PATH') ist kein Git-Repository. Pfad in config/env.sh anpassen."
fi

mkdir -p "$REPO_ROOT/.cache"
log "Erstelle KinD-Cluster '$CLUSTER_NAME' (Node-Image: $KIND_NODE_IMAGE)"
render "$REPO_ROOT/kind/cluster.yaml.tmpl" > "$REPO_ROOT/.cache/kind-cluster.yaml"
kind create cluster --image "$KIND_NODE_IMAGE" --config "$REPO_ROOT/.cache/kind-cluster.yaml" --wait 120s

log "StorageClass (Local-Path-Provisioner)"
kubectl get storageclass
if kubectl patch storageclass standard --type merge -p '{"metadata":{"annotations":{"storageclass.kubernetes.io/is-default-class":"true"}}}' >/dev/null 2>&1; then
  log "StorageClass 'standard' (local-path) ist als Default gesetzt"
else
  warn "StorageClass 'standard' nicht gefunden – bitte 'kubectl get storageclass' pruefen"
fi
