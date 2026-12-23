#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
check_prereqs

log "Installiere Traefik (Chart $TRAEFIK_CHART_VERSION)"
helm repo add traefik https://traefik.github.io/charts >/dev/null
helm repo update >/dev/null
helm upgrade --install traefik traefik/traefik \
  --version "$TRAEFIK_CHART_VERSION" \
  --namespace traefik --create-namespace \
  --values "$REPO_ROOT/traefik/values.yaml" \
  --wait --timeout 180s

kubectl -n traefik get service traefik
log "Ingress bereit: Host-Ports $HTTP_HOST_PORT/$HTTPS_HOST_PORT -> NodePorts 30080/30443"
log "Naechster Schritt: scripts/03-install-argocd.sh"
