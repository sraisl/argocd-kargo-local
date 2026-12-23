#!/usr/bin/env bash
set -euo pipefail
source "$(dirname "${BASH_SOURCE[0]}")/lib.sh"
check_prereqs

log "Installiere Argo CD (Chart $ARGOCD_CHART_VERSION, App $ARGOCD_VERSION) – Git-Quelle: $GIT_SOURCE"
helm repo add argo https://argoproj.github.io/argo-helm >/dev/null
helm repo update >/dev/null

kubectl create namespace argocd --dry-run=client -o yaml | kubectl apply -f - >/dev/null

HELM_ARGS=(upgrade --install argocd argo/argo-cd
  --version "$ARGOCD_CHART_VERSION"
  --namespace argocd --create-namespace
  --values "$REPO_ROOT/argocd/values.yaml"
  --wait --timeout 300s)

if [ "$GIT_SOURCE" = "local" ]; then
  log "Baue lokalen Repo-Server: $LOCAL_REPO_SERVER_IMAGE"
  docker build --build-arg ARGOCD_VERSION="$ARGOCD_VERSION" \
    -t "$LOCAL_REPO_SERVER_IMAGE" "$REPO_ROOT/repo-server"
  kind load docker-image "$LOCAL_REPO_SERVER_IMAGE" --name "$CLUSTER_NAME"
  HELM_ARGS+=(
    --values "$REPO_ROOT/argocd/values-local.yaml"
    --set "repoServer.image.repository=${LOCAL_REPO_SERVER_IMAGE%:*}"
    --set "repoServer.image.tag=${LOCAL_REPO_SERVER_IMAGE##*:}"
    --set "repoServer.image.imagePullPolicy=IfNotPresent"
  )
elif [ -n "$GIT_PASSWORD" ]; then
  log "Lege Repository-Credentials fuer $REMOTE_REPO_URL an"
  kubectl apply -f - <<EOF
apiVersion: v1
kind: Secret
metadata:
  name: gitops-repo
  namespace: argocd
  labels:
    argocd.argoproj.io/secret-type: repository
type: Opaque
stringData:
  url: $REMOTE_REPO_URL
  username: $GIT_USERNAME
  password: $GIT_PASSWORD
EOF
fi

helm "${HELM_ARGS[@]}"

if printf '' | base64 -d >/dev/null 2>&1; then
  B64_DECODE='base64 -d'
else
  B64_DECODE='base64 -D'
fi

log "Argo CD läuft: $(http_url argocd.localhost)  (User: admin)"
printf 'Initiales Admin-Passwort abrufen:\n'
printf '  kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath={.data.password} | %s\n' "$B64_DECODE"
log "Naechster Schritt: scripts/04-bootstrap-root-app.sh"
