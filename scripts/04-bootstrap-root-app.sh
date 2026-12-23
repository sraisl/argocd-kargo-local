#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
check_prereqs

REPO_URL_VALUE="$(repo_url)"
log "Installiere Root-Application 'bootstrap' (App-of-Apps) mit repoURL: $REPO_URL_VALUE"
render "$REPO_ROOT/bootstrap/root-app.yaml" | kubectl apply -f -

log "Warte auf Sync der Root-Application"
kubectl -n argocd wait --for=jsonpath='{.status.sync.status}'=Synced application/bootstrap --timeout=180s \
  || warn "Root-Application noch nicht synchronisiert – Details: kubectl -n argocd describe application bootstrap"

kubectl -n argocd get applications
log "Demo-Apps (sobald synchronisiert): $(http_url demo.localhost) und $(http_url hello.localhost)"
