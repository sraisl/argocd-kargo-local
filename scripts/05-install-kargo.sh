#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
check_prereqs

[ "$GIT_SOURCE" = "remote" ] || die "Kargo wird nur mit GIT_SOURCE=remote unterstützt, da Promotions ins Git-Ops-Repo geschrieben werden."
[ -n "$KARGO_ADMIN_PASSWORD_HASH" ] || die "KARGO_ADMIN_PASSWORD_HASH ist nicht gesetzt. Hash z. B. mit 'kargo hash-password' erzeugen (siehe README)."

need_cmd openssl
if [ -z "$KARGO_TOKEN_SIGNING_KEY" ]; then
  KARGO_TOKEN_SIGNING_KEY="$(openssl rand -hex 32)"
  warn "KARGO_TOKEN_SIGNING_KEY wurde fuer diese Installation neu generiert."
fi

log "Installiere cert-manager (Chart $CERT_MANAGER_CHART_VERSION)"
helm repo add jetstack https://charts.jetstack.io >/dev/null
helm repo update >/dev/null
helm upgrade --install cert-manager jetstack/cert-manager \
  --version "$CERT_MANAGER_CHART_VERSION" \
  --namespace cert-manager --create-namespace \
  --set crds.enabled=true \
  --wait --timeout 300s

log "Installiere Kargo (Chart $KARGO_CHART_VERSION)"
helm upgrade --install kargo oci://ghcr.io/akuity/kargo-charts/kargo \
  --version "$KARGO_CHART_VERSION" \
  --namespace kargo --create-namespace \
  --values "$REPO_ROOT/kargo/values.yaml" \
  --set "api.adminAccount.passwordHash=$KARGO_ADMIN_PASSWORD_HASH" \
  --set "api.adminAccount.tokenSigningKey=$KARGO_TOKEN_SIGNING_KEY" \
  --wait --timeout 600s

log "Kargo läuft: $(http_url kargo.localhost)  (User: admin)"
log "Naechste Schritte (Project, Warehouse, Stage): siehe README und https://kargo.akuity.io"
