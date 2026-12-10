#!/usr/bin/env bash
# fleet-relay-check.sh — verifica que un fleet (2..5) sirva de relevo como fleet-1.
# Uso: ./tools/connectivity/fleet-relay-check.sh fleet-2 [fleet-3 ...]
# Solo lectura: hostname + curl a GitHub y a Lenovo Jellyfin por Tailscale.
# NO ejecuta trabajo de otro frente ni cambia nada en el fleet: lo ejecuta
# el frente dueño (o con su orden), y el resultado se documenta en
# docs/CONECTIVIDAD-NUNCA-RENDIRSE.md. Si un fleet no responde, se anota
# como NO VERIFICADO / DESCONOCIDO, nunca como "caído" sin vía independiente.
# Requiere: mesh.py del monorepo principal. Ver REPLICACION-FLEETS.md ahí.
set -u
MESH_REPO="${MESH_REPO:-$HOME/workspace/kaggle-models-monorepo}"
if [ "$#" -eq 0 ]; then echo "Uso: $0 fleet-2 [fleet-3 fleet-4 fleet-5]"; exit 2; fi
for fleet in "$@"; do
  echo "== $fleet =="
  timeout 90 python3 "$MESH_REPO/ops/mesh/mesh.py" ssh "$fleet" \
    'hostname; curl -s -o /dev/null -w "github:%{http_code} %{time_total}s\n" https://api.github.com; curl -s -o /dev/null -w "jellyfin-lenovo:%{http_code} %{time_total}s\n" http://100.74.186.103:8096/System/Info/Public; curl -s -o /dev/null -w "dominio:%{http_code} %{time_total}s\n" https://civerplay.inea.mx/System/Info/Public' 2>&1 \
    || echo "$fleet: FAIL/timeout (anotar con fecha/hora, no declarar caído)"
done
echo "== FIN. Para que un fleet sea relevo vigente debe dar github 200 + jellyfin-lenovo 200, como fleet-1 (0,05 s / 0,17 s) =="
