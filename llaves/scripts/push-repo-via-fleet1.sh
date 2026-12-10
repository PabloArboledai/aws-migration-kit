#!/usr/bin/env bash
# push-repo-via-fleet1.sh — publica CUALQUIER repo local en GitHub por el puente fleet-1.
# Uso: ./push-repo-via-fleet1.sh <dir-del-repo> <owner/repo> [rama]
# Ejemplo: ./push-repo-via-fleet1.sh ~/workspace/aws-migration-kit PabloArboledai/aws-migration-kit main
# Por qué existe: el egress directo de esta VM a GitHub muere (timeout 8 s),
# pero `mesh.py ssh fleet-1` sí llega y desde fleet-1 el egress es total
# (github 200 en 0,05 s). El bundle viaja por stdin del canal mesh, en trozos
# de 256 KB (los de 1 MB se cortan a los ~45 s). Nunca --force, nunca secretos.
# Requiere: mesh.py (kaggle-models-monorepo) + llave daniela-fleet + gh en fleet-1.
set -euo pipefail
REPO_DIR="${1:?dir del repo}"; SLUG="${2:?owner/repo}"; BRANCH="${3:-main}"
REPO_DIR="$(cd "$REPO_DIR" && pwd)"
NAME="$(basename "$REPO_DIR")"
MESH_REPO="${MESH_REPO:-$HOME/workspace/kaggle-models-monorepo}"
BUNDLE_DIR="$HOME/workspace/.push-bridge"; mkdir -p "$BUNDLE_DIR"
BUNDLE="$BUNDLE_DIR/$NAME.bundle"
REMOTE="https://github.com/$SLUG.git"
echo "== 1. bundle local ($NAME @ $BRANCH) =="
cd "$REPO_DIR"
git bundle create "$BUNDLE" "$BRANCH" 2>/dev/null || git bundle create "$BUNDLE" HEAD
sha256sum "$BUNDLE"
echo "== 2. bundle a fleet-1 por stdin del canal mesh (trozos 256 KB) =="
BUNDLE_SIZE="$(stat -c %s "$BUNDLE")"
send_stdin() { # $1 = archivo local, $2 = comando remoto
  local n=0
  until cat "$1" | timeout 240 python3 "$MESH_REPO/ops/mesh/mesh.py" ssh fleet-1 "$2"; do
    n=$((n+1)); [ "$n" -ge 3 ] && { echo "FALLO tras 3 intentos enviando $1"; return 1; }
    echo "reintento $n/3 en 15 s..."; sleep 15
  done
}
if [ "$BUNDLE_SIZE" -gt 524288 ]; then
  echo "bundle grande ($BUNDLE_SIZE B): envío por trozos de 256 KB"
  rm -f "$BUNDLE_DIR/${NAME}-part-"*
  split -b 256K -d "$BUNDLE" "$BUNDLE_DIR/${NAME}-part-"
  for part in "$BUNDLE_DIR/${NAME}-part-"*; do
    name="$(basename "$part")"
    send_stdin "$part" "cat > /home/ec2-user/$name; sha256sum /home/ec2-user/$name" || exit 1
    sha256sum "$part"
  done
  timeout 240 python3 "$MESH_REPO/ops/mesh/mesh.py" ssh fleet-1 \
    "cat /home/ec2-user/${NAME}-part-* > /home/ec2-user/$NAME.bundle; sha256sum /home/ec2-user/$NAME.bundle" || exit 1
  sha256sum "$BUNDLE"
else
  send_stdin "$BUNDLE" "cat > /home/ec2-user/$NAME.bundle; sha256sum /home/ec2-user/$NAME.bundle" || exit 1
  sha256sum "$BUNDLE"
fi
echo "== 3. clone + push desde fleet-1 =="
HEAD="$(git rev-parse HEAD)"
timeout 300 python3 "$MESH_REPO/ops/mesh/mesh.py" ssh fleet-1 "
set -e
if [ -d /home/ec2-user/$NAME ]; then
  cd /home/ec2-user/$NAME
  git fetch -q /home/ec2-user/$NAME.bundle HEAD 2>/dev/null || git fetch -q /home/ec2-user/$NAME.bundle 'refs/heads/*:refs/remotes/bundle/*' || true
  git checkout -q -B $BRANCH FETCH_HEAD 2>/dev/null || git checkout -q -B $BRANCH $HEAD
else
  git clone -q /home/ec2-user/$NAME.bundle /home/ec2-user/$NAME
  cd /home/ec2-user/$NAME
  git switch -q -c $BRANCH $HEAD
fi
git remote set-url origin $REMOTE 2>/dev/null || git remote add origin $REMOTE
if gh repo view $SLUG >/dev/null 2>&1; then echo REPO-YA-EXISTE; else gh repo create $SLUG --public --source=. --remote=origin; git remote set-url origin $REMOTE; fi
git push origin $BRANCH
echo '== RECIBO =='
git ls-remote origin HEAD
"
echo "== HEAD local: $HEAD =="
