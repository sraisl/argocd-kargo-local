#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"
source "$REPO_ROOT/config/env.sh"

log() { printf '\n==> %s\n' "$*"; }
warn() { printf 'WARN: %s\n' "$*" >&2; }
die() { printf 'FEHLER: %s\n' "$*" >&2; exit 1; }

need_cmd() { command -v "$1" >/dev/null 2>&1 || die "Benötigtes Kommando fehlt: $1"; }

check_prereqs() {
  need_cmd docker
  need_cmd kind
  need_cmd helm
  need_cmd kubectl
  need_cmd git
}

repo_url() {
  case "$GIT_SOURCE" in
    local) printf 'file:///local-repos\n' ;;
    remote) printf '%s\n' "$REMOTE_REPO_URL" ;;
    *) die "GIT_SOURCE muss 'local' oder 'remote' sein (aktuell: '$GIT_SOURCE')" ;;
  esac
}

http_url() {
  if [ "$HTTP_HOST_PORT" = "80" ]; then
    printf 'http://%s\n' "$1"
  else
    printf 'http://%s:%s\n' "$1" "$HTTP_HOST_PORT"
  fi
}

render() {
  local repo_url_value
  repo_url_value="$(repo_url)"
  sed -e "s|__CLUSTER_NAME__|$CLUSTER_NAME|g" \
      -e "s|__LOCAL_REPO_HOST_PATH__|$LOCAL_REPO_HOST_PATH|g" \
      -e "s|__HTTP_HOST_PORT__|$HTTP_HOST_PORT|g" \
      -e "s|__HTTPS_HOST_PORT__|$HTTPS_HOST_PORT|g" \
      -e "s|__REPO_URL__|$repo_url_value|g" \
      -e "s|__TARGET_REVISION__|$TARGET_REVISION|g" \
      "$1"
}
