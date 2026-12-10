#!/usr/bin/env bash
# puente.sh — atajo único a los puentes de este folder.
# Uso:
#   ./puente.sh check      sonda de rutas (check-all-routes.sh)
#   ./puente.sh ssh NODO [CMD...]   mesh ssh al nodo
#   ./puente.sh push [REPO]         push a GitHub por fleet-1 (desde REPO, por defecto el repo actual)
#   ./puente.sh lenovo              copia este folder al Escritorio de Lenovo
# Nunca imprime valores. Nunca --force.
set -euo pipefail
DIR="$(cd "$(dirname "$0")/.." && pwd)"
MESH_PY="$HOME/workspace/kaggle-models-monorepo-hotfix/ops/mesh/mesh.py"
cmd="${1:-check}"
case "$cmd" in
  check)
    bash "$DIR/scripts/check-all-routes.sh"
    ;;
  ssh)
    shift
    python3 "$MESH_PY" ssh "$@"
    ;;
  push)
    repo="${2:-$PWD}"
    (cd "$repo" && bash "$DIR/scripts/push-via-fleet1.sh")
    ;;
  lenovo)
    python3 "$MESH_PY" scp -r "$DIR" "lenovo:C:/Users/Usuario/Desktop/llaves/"
    python3 "$MESH_PY" ssh lenovo "dir C:\Users\Usuario\Desktop\llaves"
    ;;
  *)
    echo "Uso: $0 {check|ssh|push|lenovo}" >&2; exit 2
    ;;
esac
