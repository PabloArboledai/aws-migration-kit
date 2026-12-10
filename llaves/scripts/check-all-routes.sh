#!/usr/bin/env bash
# check-all-routes.sh — sonda de solo lectura de todas las vías del playbook.
# Uso: ./tools/connectivity/check-all-routes.sh
# No modifica nada, no toca CiverCode, no para nada. Timeouts cortos (8 s).
# Salida: una línea por vía con código/tiempo o error exacto + hora MST.
# Ver docs/CONECTIVIDAD-NUNCA-RENDIRSE.md. Regla: nunca rendirse — si una
# vía falla, el siguiente paso está en el playbook, no en rendirse.
set -u
MESH_REPO="${MESH_REPO:-$HOME/workspace/kaggle-models-monorepo}"
now() { TZ=America/Ciudad_Juarez date '+%H:%M:%S MST'; }
say() { printf '%s | %s\n' "$(now)" "$*"; }

say "== 1. curl directo (proxy de entorno :3128), timeout 8 =="
for u in https://api.github.com https://github.com https://jellyfin.org https://www.youtube.com; do
  out=$(timeout 8 curl -s -o /dev/null -w "%{http_code} %{time_total}s" "$u" 2>&1) || out="FAIL exit=$? (timeout 8s)"
  say "directo $u -> $out"
done

say "== 2. curl por fwdproxy :18080, timeout 8 =="
for u in https://api.github.com https://jellyfin.org; do
  out=$(timeout 8 curl -s -x http://127.0.0.1:18080 -o /dev/null -w "%{http_code} %{time_total}s" "$u" 2>&1) || out="FAIL exit=$? (timeout 8s)"
  say "fwdproxy $u -> $out"
done

say "== 3. fwdproxy vivo? (solo CONNECT, 405 esperado) =="
timeout 5 curl -s -x http://127.0.0.1:18080 http://example.com/ 2>&1 | head -c 120; echo

say "== 4. git ls-remote (timeout 10) =="
timeout 10 git ls-remote https://github.com/PabloArboledai/video-skills-monorepo.git HEAD 2>&1 | head -c 120 || say "git ls-remote: FAIL/timeout"

say "== 5. relevo fleet-1 por mesh.py ssh (timeout 60) =="
if [ -x "$MESH_REPO/ops/mesh/mesh.py" ]; then
  timeout 60 python3 "$MESH_REPO/ops/mesh/mesh.py" ssh fleet-1 \
    'hostname; curl -s -o /dev/null -w "github:%{http_code} %{time_total}s\n" https://api.github.com; curl -s -o /dev/null -w "jellyfin-lenovo:%{http_code} %{time_total}s\n" http://100.74.186.103:8096/System/Info/Public' 2>&1 | while read -r l; do say "fleet-1: $l"; done
else
  say "fleet-1: mesh.py no encontrado en $MESH_REPO"
fi

say "== 6. civerplay.inea.mx (timeout 8; 000 no concluye nada sobre su estado real si el egress está caído) =="
out=$(timeout 8 curl -s -o /dev/null -w "%{http_code} %{time_total}s" https://civerplay.inea.mx/System/Info/Public 2>&1) || out="FAIL exit=$? (timeout 8s)"
say "civerplay.inea.mx -> $out"
say "== FIN. Anota cada resultado con fecha/hora en docs/CONECTIVIDAD-NUNCA-RENDIRSE.md =="
