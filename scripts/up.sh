#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
check_prereqs

"$SCRIPT_DIR/01-create-cluster.sh"
"$SCRIPT_DIR/02-install-traefik.sh"
"$SCRIPT_DIR/03-install-argocd.sh"
"$SCRIPT_DIR/04-bootstrap-root-app.sh"
if [ "$WITH_KARGO" = "true" ]; then
  "$SCRIPT_DIR/05-install-kargo.sh"
fi
log "Fertig. Uebersicht: scripts/status.sh – Abbau: scripts/destroy.sh"
