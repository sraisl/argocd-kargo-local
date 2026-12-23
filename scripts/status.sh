#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
check_prereqs

log "Pods"
kubectl get pods -A
log "Applications"
kubectl -n argocd get applications 2>/dev/null || warn "Keine Applications gefunden"
log "Ingresses"
kubectl get ingress -A
log "URLs"
printf '  Argo CD: %s\n' "$(http_url argocd.localhost)"
printf '  Demo:    %s\n' "$(http_url demo.localhost)"
printf '  Hello:   %s\n' "$(http_url hello.localhost)"
if [ "$WITH_KARGO" = "true" ]; then
  printf '  Kargo:   %s\n' "$(http_url kargo.localhost)"
fi
