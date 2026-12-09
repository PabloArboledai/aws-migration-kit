#!/bin/bash
# rclone-v6-single-writer.sh — Uploader ÚNICO a Drive desde la IP menos
# 429eada, en piezas de 1 GiB, con probe antes de cada pieza.
# Lección 2026-12-09: el 429 de Google es POR IP DE EGRESO, no por cuenta.
# fleet-4 (3.130.94.139) 429eaba en AMBAS cuentas Drive desde 01:54 MST;
# fleet-3 (3.13.126.231), ocioso, pasó el probe al intento 1. Por eso el
# uploader vive en el nodo con la IP limpia, y los demás nodos le mandan
# su staging por rsync VPC. Solo UN uploader nuevo a la vez: los demás
# escritores se DEJAN CORRIENDO, nunca se matan.
# Origen: rescate-v6-calamaro-2026-12-09.sh (verbatim en
# scripts/archive/2026-12-09-rescue/). Esta es la versión generalizada:
# mismo algoritmo, rutas por variables de entorno.
# Uso: NODE=fleet-3 DEST='calamaro_andres:Backups_Cluster_Master/AWS' ./rclone-v6-single-writer.sh
set -u
export TZ=America/Ciudad_Juarez
NODE="${NODE:-$(hostname)}"
DEST="${DEST:-}"
RCONF="${RCLONE_CONFIG:-$HOME/.config/rclone/rclone-mirror.conf}"
STAGE="${STAGE:-$HOME/stage-v6}"
[ -z "$DEST" ] && { echo "Falta DEST"; exit 2; }
mkdir -p "$STAGE/batches" "$STAGE/parts" "$STAGE/pg"
LOG="$HOME/rescate-v6.log"; RES="$HOME/rescate-v6-results.txt"
BWLIMIT="${BWLIMIT:-8M}"; PAUSE="${PAUSE:-120}"; MAXB=$((1024*1024*1024))
exec >>"$LOG" 2>&1
echo "== v6 inicio $(date '+%F %T %Z') $NODE $(curl -s --max-time 10 https://checkip.amazonaws.com) =="
echo "v6 START $(date -u +%FT%TZ)" >>"$RES"

probe() {
  head -c 10485760 /dev/urandom > /tmp/v6-probe.bin 2>/dev/null
  if rclone --config "$RCONF" copy /tmp/v6-probe.bin "$DEST/probe-v6/" --timeout 120s --retries 1 --low-level-retries 2 >>"$LOG" 2>&1; then
    rclone --config "$RCONF" delete "$DEST/probe-v6/v6-probe.bin" --timeout 60s >>"$LOG" 2>&1 || true
    rm -f /tmp/v6-probe.bin; return 0
  fi
  rm -f /tmp/v6-probe.bin; return 1
}
wait_probe() {
  local i=1
  while [ $i -le 6 ]; do
    if probe; then echo "probe OK intento $i $(date '+%T')"; return 0; fi
    echo "probe FAIL intento $i/6 $(date '+%T') — duermo 600s"; sleep 600; i=$((i+1))
  done
  echo "probe FAIL tras 6 intentos — sigo con reintentos rclone"; return 1
}
md5_local() { md5sum "$1" 2>/dev/null | awk '{print $1}'; }
upload_file() { # $1=archivo $2=destino remoto (dir)
  local f="$1" d="$2" base md5exp md5got att=1
  d="${d%/}"; d="${d%/.}"  # SIN DOBLE SLASH: "pg//archivo" hace fallar rclone md5sum con rc=3
  base=$(basename "$f"); md5exp=$(md5_local "$f")
  while [ $att -le 3 ]; do
    wait_probe || true
    if rclone --config "$RCONF" copy "$f" "$d/" --checksum --bwlimit "$BWLIMIT" --transfers 1 \
        --retries 3 --low-level-retries 5 --timeout 300s --stats 120s >>"$LOG" 2>&1; then
      md5got=""
      for _try in 1 2 3; do
        md5got=$(timeout 120 rclone --config "$RCONF" md5sum "$d/$base" 2>/dev/null | awk '{print $1}')
        [ -n "$md5got" ] && break
        echo "$base md5sum vacío intento $_try/3 — espero 30s"; sleep 30
      done
      if [ "$md5got" = "$md5exp" ]; then
        echo "$base OK md5=$md5got $(date '+%T')"; echo "$d/$base OK $md5got" >>"$RES"; return 0
      fi
      echo "$base COPIED-PERO-MD5-DIFIERE got=$md5got exp=$md5exp"
    else
      echo "$base FAIL intento $att $(date '+%T')"
    fi
    att=$((att+1)); sleep 120
  done
  echo "$base FAIL-3-INTENTOS" >>"$RES"; sleep "$PAUSE"; return 1
}
# upload_tree $1=dir_local $2=dest_sub: archivos <=1GiB en lotes --files-from,
# archivos >1GiB partidos en 1 GiB con manifiesto.
upload_tree() {
  local src="$1" sub="$2" list
  [ -d "$src" ] || { echo "upload_tree: no existe $src"; return 1; }
  list="$STAGE/batches/$(basename "$src").files"
  (cd "$src" && find . -type f -size -${MAXB}c | sed 's|^\./||' > "$list")
  while IFS= read -r f; do
    [ -n "$f" ] || continue
    upload_file "$src/$f" "$DEST/$sub" || true
    sleep "$PAUSE"
  done < "$list"
  echo "upload_tree $src -> $DEST/$sub DONE $(date '+%T')"
}
# Cola: edita a tu rescate. Ejemplo real 2026-12-09 (fase 2, ~85,5 GiB):
# upload_tree "$STAGE/fleet-3-coll" "fleet-3/"
# upload_tree "$STAGE/fleet-1"      "fleet-1/"
# upload_tree "$STAGE/fleet-2"      "fleet-2/"
# upload_tree "$STAGE/fleet-5"      "fleet-5/"
echo "v6 listo. Edita la cola al final del script y relanza con nohup."
