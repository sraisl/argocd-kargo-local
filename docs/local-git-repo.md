# Lokales Git-Repo ohne Server (`file://`)

## Ziel

ArgoCD soll ein Git-Repository nutzen, das nur als Verzeichnis auf dem Host
existiert – ohne Gitea/GitLab/git daemon oder anderen Serverprozess.

## Mechanismus

```
Host-Clone (z. B. $HOME/argocd-kargo-local)
  │  kind extraMounts (auf ALLEN Nodes, readOnly)
  ▼
/local-repos im KinD-Node
  │  hostPath-Volume (argocd/values-local.yaml)
  ▼
/local-repos im Repo-Server-Pod
  │  repoURL: file:///local-repos in den Applications
  ▼
ArgoCD klont/fetch t wie bei jedem anderen Repo
```

Wichtig: Der Mount muss auf **allen** Nodes existieren, weil der Repo-Server-Pod
auf jedem Node landen kann. `kind/cluster.yaml.tmpl` mountet deshalb dieselbe
Host-Path auf Control-Plane und beide Worker.

## Warum ein eigenes Repo-Server-Image?

Fachlich nötig ist nur der Volume-Mount. Das Image in `repo-server/Dockerfile`
ist eine minimale Ableitung von `quay.io/argoproj/argocd` mit genau einer
Änderung:

```
RUN git config --system --add safe.directory '*'
```

Hintergrund:

- Der Repo-Server läuft als UID 999, die gemounteten Dateien gehören typischerweise
  der Host-UID. Git verweigert dann den Zugriff mit "detected dubious ownership".
- `safe.directory` kann nicht zuverlässig per Deployment-`env` gesetzt werden:
  ArgoCD setzt für seine Git-Aufrufe eigene `GIT_CONFIG_COUNT`/`GIT_CONFIG_KEY_*`
  Variablen (`BuiltinGitConfigEnv` in `util/git/client.go`) und überschreibt damit
  gleichnamige Env-Variablen. Die systemweite Gitconfig im Image ist davon unberührt.

## Verifikation des Mechanismus

Geprüft gegen ArgoCD **v3.6.7** (`util/git`, go-git v5.19.2) mit einem echten
lokalen Repository und `repoURL = file:///tmp/filetest-repo`:

- `git.TestRepo(...)`: OK
- `NewClient`, `Init`, `Fetch`, `Checkout("main")`, `LsRemote("HEAD")`,
  `LsRefs`, `CommitSHA`, `LsFiles`: alle OK

ArgoCD v3 führt die Git-Operationen über die Git-CLI aus (im Test sichtbar als
`git fetch origin --tags --force --prune`, `git checkout --force main`,
`git ls-remote`, `git ls-files`). Das offizielle Image installiert `git`
per `apt` (siehe `Dockerfile` im ArgoCD-Quellrepo), die CLI kann `file://`
von Natur aus. Eine Source-Modifikation von ArgoCD ist daher nicht nötig.

## Grenzen

- **Nur committete Stände:** Uncommitted Changes im Host-Clone sind für ArgoCD
  unsichtbar. Nach `git commit` sieht ArgoCD den neuen Stand beim nächsten
  Refresh (Standard-Pollintervall ca. 3 Minuten) bzw. sofort nach manuellem Refresh.
- **Read-only:** Der Mount ist durchgehend readOnly. ArgoCD verändert das Repo nicht.
- **Kein Kargo im Lokal-Modus:** Kargo schreibt Promotions ins Git-Ops-Repo.
  Das ist mit einem read-only Filesystem-Mount nicht sinnvoll abbildbar;
  `scripts/05-install-kargo.sh` bricht im Lokal-Modus deshalb bewusst ab.
- **AppProject:** Das Projekt muss die Source-Repo-URL erlauben. Das Default-Projekt
  hat `sourceRepos: ['*']` und passt daher out of the box.
- **Anlegen der Applications:** Die Skripte nutzen `kubectl apply`. UI/CLI von
  ArgoCD validieren Repo-URLs beim Anlegen teils anders; für `file://` ist der
  Weg über die Manifeste der robuste.

## Remote-Alternative

Im Remote-Modus (`GIT_SOURCE=remote`) bleibt alles gleich, nur die `repoURL`
zeigen auf `REMOTE_REPO_URL` (Standard: dieses GitHub-Repo). Für private Repos
legen `GIT_USERNAME`/`GIT_PASSWORD` ein Repository-Secret mit dem Label
`argocd.argoproj.io/secret-type: repository` an. Die Child-Applications bekommen
die URL per Helm-Values von der Root-Application durchgereicht – deshalb
funktioniert derselbe Repo-Stand lokal und remote unverändert.
