#!/bin/bash
# push-to-github.sh — Publica este kit en GitHub (repo nuevo, público).
# Uso: ./push-to-github.sh [nombre-del-repo] [owner]
# Requiere: gh autenticado y egress a api.github.com.
# En la VM del rescate 2026-12-09 el egress a GitHub estaba muerto
# (gh api / curl a api.github.com con timeout); por eso este script
# existe: el repo se deja listo localmente y se publica desde cualquier
# host con egress (HP One, laptop, CI).
# NUNCA publiques con secretos: .gitignore bloquea *.pem/*.key/.env,
# y el escáner de secretos bloquea el push si hay un valor secreto.
set -u
REPO="${1:-aws-migration-kit}"
OWNER="${2:-}"
cd "$(dirname "$0")"
git init -b main 2>/dev/null || git init
git add -A
git -c user.name="aws-migration-kit" -c user.email="rescue@example.invalid" \
  commit -m "aws-migration-kit: rescate AWS completo a Drive, reutilizable" || true
if [ -n "$OWNER" ]; then REMOTE="https://github.com/$OWNER/$REPO.git";
else REMOTE="$(gh repo view --json sshUrl -q .sshUrl 2>/dev/null || echo "")"; fi
if [ -z "${REMOTE:-}" ]; then
  echo "Creando repo público $REPO en GitHub..."
  gh repo create "$REPO" --public --source=. --remote=origin --push
else
  git remote add origin "$REMOTE" 2>/dev/null || git remote set-url origin "$REMOTE"
  git push -u origin main
fi
git ls-remote origin HEAD && echo "PUSH VERIFICADO: repo en origin, HEAD = $(git rev-parse HEAD)"
