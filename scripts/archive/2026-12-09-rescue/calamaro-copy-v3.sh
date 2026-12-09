#!/bin/bash
# calamaro-copy-v3.sh — Rescate fleet-1/2/3/5 (+ chunks fleet-4 verificados) a Calamaro Andrés
# Lanzado 2026-12-09 ~05:35 MST por subagente rescate-aws (sesión 2d7ea7d5).
# NO duplica: v1/v2 (calamaro-copy) terminaron 04:21 MST con solo chunk 05 OK.
# v5 (hola_planets) sigue corriendo en paralelo hacia OTRA cuenta Drive — no se toca.
# Reglas: solo rclone copy, nunca sync; nada parado, nada encendido, nada borrado.
# Destino: calamaro_andres:Backups_Cluster_Master/AWS/
# Fuentes: (A) tars VERIFICADOS en hola_planets (Drive->Drive); (B) /opt/migracion en disco vivo fleet-4.
set -u
CFG="$HOME/.config/rclone/rclone-mirror.conf"
LOG="$HOME/fleet4-backup-work/calamaro-copy-v3.log"
RES="$HOME/fleet4-backup-work/results-calamaro-v3.txt"
DEST="calamaro_andres:Backups_Cluster_Master/AWS"
SRC="hola_planets:Backups_Cluster_Master/fleet-4/2026-12-09"
BWLIMIT="8M"
exec >>"$LOG" 2>&1
echo "== v3 inicio $(date '+%Y-%m-%d %H:%M:%S %Z') =="
echo "v3 START $(date -u +%FT%TZ)" >>"$RES"

probe() { # $1 = intento; 0 = ok, 1 = throttle/otro fallo
  head -c 10485760 /dev/urandom > /tmp/calamaro-probe-v3.bin 2>/dev/null
  if rclone --config "$CFG" copy /tmp/calamaro-probe-v3.bin "$DEST/probe-v3/" --timeout 120s --retries 1 --low-level-retries 2 >>"$LOG" 2>&1; then
    rclone --config "$CFG" delete "$DEST/probe-v3/calamaro-probe-v3.bin" --timeout 60s >>"$LOG" 2>&1 || true
    rm -f /tmp/calamaro-probe-v3.bin
    return 0
  fi
  rm -f /tmp/calamaro-probe-v3.bin
  return 1
}

wait_probe() { # espera hasta que el probe pase, max 6 intentos x 10 min
  local i=1
  while [ $i -le 6 ]; do
    if probe; then echo "probe OK intento $i $(date '+%H:%M:%S')"; return 0; fi
    echo "probe FAIL (429?) intento $i/6 $(date '+%H:%M:%S') — duermo 600s"
    sleep 600
    i=$((i+1))
  done
  echo "probe FAIL tras 6 intentos — sigo de todos modos con reintentos rclone"
  return 1
}

copy_tar() { # $1=archivo $2=subdestino $3=md5 esperado
  local f="$1" sub="$2" md5exp="$3"
  echo "== chunk $f -> $sub $(date '+%H:%M:%S') =="
  wait_probe || true
  rclone --config "$CFG" copy "$SRC/$f" "$DEST/$sub/" --checksum --bwlimit "$BWLIMIT" \
    --transfers 1 --checkers 4 --retries 6 --low-level-retries 8 \
    --timeout 300s --stats 300s
  local rc=$?
  if [ $rc -eq 0 ]; then
    local md5got
    md5got=$(rclone --config "$CFG" md5sum "$DEST/$sub/$f" 2>/dev/null | awk '{print $1}')
    if [ "$md5got" = "$md5exp" ]; then
      echo "$f OK md5=$md5got $(date '+%H:%M:%S')"
      echo "$f OK $md5got" >>"$RES"
    else
      echo "$f COPIED-PERO-MD5-DIFIERE got=$md5got exp=$md5exp"
      echo "$f MD5-DIFF got=$md5got exp=$md5exp" >>"$RES"
    fi
  else
    echo "$f FAIL rclone_rc=$rc $(date '+%H:%M:%S')"
    echo "$f FAIL rclone_rc=$rc" >>"$RES"
  fi
  sleep 300
}

copy_tree() { # $1=origen local $2=subdestino
  local src="$1" sub="$2"
  echo "== tree $src -> $sub $(date '+%H:%M:%S') =="
  wait_probe || true
  rclone --config "$CFG" copy "$src" "$DEST/$sub/" --checksum --bwlimit "$BWLIMIT" \
    --transfers 2 --checkers 4 --retries 10 --low-level-retries 8 \
    --timeout 300s --stats 300s
  local rc=$?
  echo "tree $sub copy_rc=$rc $(date '+%H:%M:%S')"
  echo "$sub tree copy_rc=$rc" >>"$RES"
  if [ $rc -eq 0 ]; then
    rclone --config "$CFG" check "$src" "$DEST/$sub/" --one-way --timeout 300s >>"$LOG" 2>&1
    local crc=$?
    echo "tree $sub check_rc=$crc $(date '+%H:%M:%S')"
    echo "$sub tree check_rc=$crc" >>"$RES"
  fi
  sleep 300
}

# Paso A — tars verificados en hola_planets (MD5 de respaldo-fleet4-drive-2026-12-09.md)
copy_tar "01-opt-migracion-fleet-1.tar"  "fleet-1/2026-12-09" "ab6a82270b1386f741a754065553910d"
copy_tar "03-opt-migracion-fleet-3.tar"  "fleet-3/2026-12-09" "ea27dbec9793a93057a09026dd77afdc"
copy_tar "08-opt-fleet-backups.tar"      "fleet-4/2026-12-09" "63cf84384a8c35c9bb3dc0969948cbab"
copy_tar "09-home-ec2-user.tar"          "fleet-4/2026-12-09" "49020e2c99d3e46156c4e4696994bf7f"
# chunk 05 ya OK en Calamaro en v1/v2: solo verificar presencia
if rclone --config "$CFG" lsl "$DEST/fleet-4/2026-12-09/05-opt-migracion-resto.tar" >>"$LOG" 2>&1; then
  echo "05-opt-migracion-resto.tar YA-EN-CALAMARO (v1/v2)"
  echo "05-opt-migracion-resto.tar YA-EN-CALAMARO" >>"$RES"
fi

# Paso B — árboles fleet-2 y fleet-5 directo del disco (no existen tars verificados en hola aún)
copy_tree "/opt/migracion/fleet-2" "fleet-2/2026-12-09/tree"
copy_tree "/opt/migracion/fleet-5" "fleet-5/2026-12-09/tree"

echo "== v3 fin $(date '+%Y-%m-%d %H:%M:%S %Z') =="
echo "v3 END $(date -u +%FT%TZ)" >>"$RES"
