# ArgoCD-/Kargo-POC auf KinD (lokal, macOS)

Lokale POC-Umgebung für ArgoCD und optional Kargo:

- KinD-Cluster (1 Control-Plane + 2 Worker) mit Local-Path-Storage (StorageClass `standard`)
- Traefik als Ingress Controller (NodePorts 30080/30443 auf Host-Ports 80/443 gemappt)
- ArgoCD mit App-of-Apps (Root-Application `bootstrap` + Helm-Chart mit Child-Applications)
- Git-Quelle umschaltbar: lokales Filesystem-Repo (`file://`, ohne Git-Server) oder Remote-Repo (GitHub)
- Kargo optional (nur Remote-Modus) inkl. cert-manager

## Architektur

```
Git-Clone auf dem Host ──extraMounts (readOnly)──► /local-repos auf ALLEN KinD-Nodes
                                                    │ hostPath-Volume
                                                    ▼
                              Repo-Server-Pod: repoURL file:///local-repos

Browser ──:80/:443──► extraPortMappings ──► Traefik (NodePort 30080/30443)
                                                ├── argocd.localhost
                                                ├── demo.localhost / hello.localhost
                                                └── kargo.localhost (optional)
```

## Voraussetzungen

- macOS mit Docker Desktop (läuft)
- CLIs: `kind`, `helm`, `kubectl`, `git`, `docker`
- Host-Ports 80/443 frei (andernfalls `HTTP_HOST_PORT`/`HTTPS_HOST_PORT` in `config/env.sh` ändern)
- Dieses Repo als lokaler Klon – standardmäßig dient genau dieser Klon als GitOps-Repo

## Schnellstart (lokaler Modus)

> **Vor dem Merge dieses PRs zuerst den Abschnitt [PR-Branch testen](#pr-branch-testen-vor-dem-merge) lesen:** `main` enthält noch nicht die POC-Dateien.

```bash
./scripts/up.sh
```

Das führt nacheinander aus:

1. `scripts/01-create-cluster.sh` – KinD-Cluster, StorageClass als Default
2. `scripts/02-install-traefik.sh` – Traefik
3. `scripts/03-install-argocd.sh` – baut das Repo-Server-Image, lädt es in KinD, installiert ArgoCD
4. `scripts/04-bootstrap-root-app.sh` – installiert die Root-Application

Die Einzelschritte können auch separat ausgeführt werden. Zentrale Konfiguration: `config/env.sh`.

## PR-Branch testen (vor dem Merge)

Solange dieser PR nicht gemergt ist, enthält `main` nur die initiale README. Die POC-Dateien liegen im Branch `vibe/argocd-kargo-poc-48811c`. `TARGET_REVISION` muss deshalb auf einen Branch zeigen, der diese Dateien tatsächlich enthält.

### Lokal-Modus

Den PR-Stand in einen neuen lokalen Branch holen:

```bash
cd /pfad/zu/argocd-kargo-local
git fetch origin vibe/argocd-kargo-poc-48811c
git switch -c poc-lokal FETCH_HEAD
```

Falls `poc-lokal` bereits existiert, einen anderen Branch-Namen wählen. Danach in `config/env.sh` setzen:

```bash
export GIT_SOURCE="local"
export LOCAL_REPO_HOST_PATH="/pfad/zu/argocd-kargo-local"
export TARGET_REVISION="poc-lokal"
```

`LOCAL_REPO_HOST_PATH` muss auf das Wurzelverzeichnis genau dieses Klons zeigen. `TARGET_REVISION` muss ein Branch in diesem Klon sein, der die Dateien **committet** enthält. Uncommittete Änderungen sieht ArgoCD nicht.

Bei einer Neuinstallation anschließend `./scripts/up.sh` ausführen. Bei einem bereits bestehenden Cluster reicht `./scripts/04-bootstrap-root-app.sh`, um die Root-Application mit der korrigierten Revision zu aktualisieren.

### Remote-Modus

In `config/env.sh` setzen:

```bash
export GIT_SOURCE="remote"
export TARGET_REVISION="vibe/argocd-kargo-poc-48811c"
```

Danach ebenfalls neu installieren oder bei einem bestehenden Cluster `./scripts/04-bootstrap-root-app.sh` ausführen.

Alternativ kann der PR gemergt werden. Danach enthält auch `main` die POC-Dateien und `TARGET_REVISION="main"` kann verwendet werden.

## Zugriff

| Service | URL |
| --- | --- |
| ArgoCD | http://argocd.localhost |
| Demo-App | http://demo.localhost |
| Hello-App | http://hello.localhost |
| Kargo (optional) | http://kargo.localhost |

Falls `*.localhost` nicht zu 127.0.0.1 auflöst:

```bash
sudo sh -c 'echo "127.0.0.1 argocd.localhost demo.localhost hello.localhost kargo.localhost" >> /etc/hosts'
```

ArgoCD-Login: User `admin`, initiales Passwort:

```bash
kubectl -n argocd get secret argocd-initial-admin-secret -o jsonpath={.data.password} | base64 -D
```

(`base64 -d` auf Linux, `base64 -D` auf macOS – das Installationsskript gibt den passenden Befehl aus.)
Bei abweichendem `HTTP_HOST_PORT` enthalten die URLs den Port, z. B. `http://argocd.localhost:8080`.

## Remote-Modus

```bash
GIT_SOURCE=remote ./scripts/up.sh
```

- Die Applications nutzen dann `REMOTE_REPO_URL` (Standard: dieses GitHub-Repo); der Stand muss dazu gepusht sein.
- Für private Repos `GIT_USERNAME` und `GIT_PASSWORD` in `config/env.sh` setzen – das Skript legt ein Repository-Secret mit dem Label `argocd.argoproj.io/secret-type: repository` an.

## Kargo (optional)

Voraussetzung: **Remote-Modus.** Kargo schreibt Promotions ins Git-Ops-Repo; mit dem read-only Filesystem-Mount ist das nicht sinnvoll abbildbar, deshalb bricht `scripts/05-install-kargo.sh` im Lokal-Modus bewusst ab.

```bash
GIT_SOURCE=remote WITH_KARGO=true \
KARGO_ADMIN_PASSWORD_HASH='$2y$10$...' \
./scripts/up.sh
```

- Password-Hash z. B. mit der Kargo-CLI erzeugen: `kargo hash-password` (CLI: https://github.com/akuity/kargo/releases)
- `KARGO_TOKEN_SIGNING_KEY` ist optional und wird sonst für die Installation generiert.
- Installiert cert-manager (inkl. CRDs) und das Kargo-Chart; UI unter http://kargo.localhost.
- Erste Schritte mit Project/Warehouse/Stage: https://kargo.akuity.io

Nur Kargo nachträglich auf einem bestehenden Remote-Setup:

```bash
GIT_SOURCE=remote KARGO_ADMIN_PASSWORD_HASH='$2y$10$...' ./scripts/05-install-kargo.sh
```

## Konfiguration (config/env.sh)

| Variable | Default | Bedeutung |
| --- | --- | --- |
| `GIT_SOURCE` | `local` | `local` (`file://`) oder `remote` (HTTPS) |
| `LOCAL_REPO_HOST_PATH` | dieses Repo | Host-Pfad des Git-Repos für den Lokal-Modus |
| `REMOTE_REPO_URL` | `https://github.com/sraisl/argocd-kargo-local.git` | Remote-Repo-URL |
| `TARGET_REVISION` | `main` | Branch/Revision |
| `HTTP_HOST_PORT` / `HTTPS_HOST_PORT` | `80` / `443` | Host-Ports für Traefik |
| `CLUSTER_NAME` | `argocd-kargo-local` | KinD-Clustername |
| `WITH_KARGO` | `false` | Kargo mitinstallieren |
| `KARGO_ADMIN_PASSWORD_HASH` | – | bcrypt-Hash für den Kargo-Admin |
| `ARGOCD_CHART_VERSION`, `ARGOCD_VERSION`, `TRAEFIK_CHART_VERSION`, `CERT_MANAGER_CHART_VERSION`, `KARGO_CHART_VERSION`, `KIND_NODE_IMAGE` | gepinnt | Versionsstände |

## Repo-Aufbau

```
config/env.sh               Zentrale Konfiguration
kind/cluster.yaml.tmpl      KinD-Config (Port-Mappings, Mounts auf allen Nodes)
traefik/values.yaml         Traefik: NodePort 30080/30443, Default IngressClass
argocd/values.yaml          ArgoCD: Ingress, server.insecure
argocd/values-local.yaml    Repo-Server: hostPath-Volume /local-repos
repo-server/Dockerfile      Minimal-Image: git safe.directory '*'
kargo/values.yaml           Kargo: HTTP-Ingress via Traefik
bootstrap/root-app.yaml     Root-Application (Template, wird vom Skript gerendert)
bootstrap/apps/             Helm-Chart mit Child-Applications (App-of-Apps)
apps/demo-nginx/            Demo-Workload (demo.localhost)
apps/demo-hello/            Zweite Demo-Workload (hello.localhost)
scripts/                    Installations-, Status- und Destroy-Skripte
docs/local-git-repo.md      Deep Dive zum file://-Mechanismus
```

## App-of-Apps

- `bootstrap` (Root) zeigt auf `bootstrap/apps` und rendert das Helm-Chart.
- Die Root-Application übergibt `repoURL` und `targetRevision` als Helm-Values – deshalb funktionieren dieselben Child-Manifeste lokal (`file:///local-repos`) und remote (HTTPS) ohne Anpassung.
- Neue App: Template in `bootstrap/apps/templates/` plus Manifeste unter `apps/<name>/` anlegen und committen (im Remote-Modus zusätzlich pushen). ArgoCD rollt sie automatisch aus.

## Lokales Git-Repo ohne Server

Kurzversion: Host-Clone → `extraMounts` auf allen Nodes → `hostPath`-Volume im Repo-Server → `repoURL: file:///local-repos`. Ein minimales Custom-Image setzt `git config --system safe.directory '*'`, weil der Repo-Server als UID 999 läuft und Git sonst den Zugriff auf host-eigene Dateien verweigert.

Wichtig: ArgoCD sieht nur **committete** Änderungen. Nach `git commit` holt ArgoCD den neuen Stand beim nächsten Refresh (Standard ca. 3 Minuten).

Details, Verifikationsnachweise und Grenzen: [docs/local-git-repo.md](docs/local-git-repo.md)

## Troubleshooting

- **`bootstrap/apps: app path does not exist`:** ArgoCD liest einen Git-Stand ohne dieses Verzeichnis. Prüfen, ob `TARGET_REVISION` auf einen Branch mit den POC-Dateien zeigt; vor dem PR-Merge ist das nicht `main`. Siehe [PR-Branch testen](#pr-branch-testen-vor-dem-merge). Im Lokal-Modus zusätzlich `LOCAL_REPO_HOST_PATH` prüfen und sicherstellen, dass die Dateien committed sind. Nach der Korrektur `./scripts/04-bootstrap-root-app.sh` erneut ausführen.
- **`*.localhost` nicht erreichbar:** /etc/hosts-Eintrag siehe oben.
- **Ports belegt:** `HTTP_HOST_PORT=8080 HTTPS_HOST_PORT=8443` setzen und Cluster neu erstellen.
- **`detected dubious ownership` im Repo-Server:** Custom-Image wurde nicht gebaut/geladen → `scripts/03-install-argocd.sh` erneut ausführen.
- **Repo-Server findet `file:///local-repos` nicht:** `LOCAL_REPO_HOST_PATH` muss unter einem von Docker Desktop geteilten Pfad liegen (Standard: `$HOME`) und für UID 999 lesbar sein (im Zweifel `chmod -R o+rX`).
- **Kargo bricht im Lokal-Modus ab:** beabsichtigt, siehe oben.

## Verifikationsstand

- `file://` mit echtem ArgoCD-v3.6.7-Code getestet (`util/git`: `TestRepo`, `Init`, `Fetch`, `Checkout`, `LsRemote`, `LsRefs`, `LsFiles` – alle OK).
- `helm template` für Traefik 43.3.1, ArgoCD 10.20.13, Kargo 1.12.10 und cert-manager v1.22.0 erfolgreich; Ingress-, Service- und Volume-Rendering geprüft.
- `bash -n` und YAML-Parsing für alle Skripte und Manifeste.
- **Nicht getestet:** der komplette Cluster-Lauf (Erstellungs-Sandbox ohne Docker-Daemon). Bitte beim ersten Lauf prüfen und Probleme als Issue melden.

## Abbau

```bash
./scripts/destroy.sh
```

Löscht den KinD-Cluster. Der /etc/hosts-Eintrag kann bleiben.
