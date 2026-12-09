#!/bin/bash
# rclone-direct.sh — Copia de disco DIRECTO desde su propio servidor a
# Drive, archivo por archivo, con probe anti-429 y ventana de escritor único.
# Origen: directo-calamaro.sh (rescate 2026-12-09), generalizado.
# PARA DISCOS CON MUCHOS ARCHIVOS PEQUEÑOS USA pack-disk-tars.sh EN VEZ
# DE ESTE SCRIPT: 280.591 archivos a 50/min = ~93 h. Este script es para
# /etc y árboles pequeños, o cuando el tar no aplica.
# Uso: NODE=fleet-1 DEST='calamaro_andres:Backups_Cluster_Master/AWS-.../fleet-1/' ./rclone-direct.sh
# Exclusiones de credenciales: NUNCA se sube en claro .aws/.ssh/.env/*.pem/*.key.
set -u
export TZ=America/Ciudad_Juarez
NODE="${NODE:-fleet-1}"
DEST="${DEST:-}"
RCONF="${RCLONE_CONFIG:-$HOME/.config/rclone/rclone-mirror.conf}"
WORK="${WORK:-$HOME/${NODE}-backup-work}"
[ -z "$DEST" ] && { echo "Falta DEST (remoto Drive destino)"; exit 2; }
mkdir -p "$WORK"
LOG="$WORK/direct.log"; RES="$WORK/results-direct.txt"
echo "DIRECT START $NODE $(date '+%F %T %Z')" | tee -a "$RES" "$LOG"

probe() { # probe 10 MB, hasta 6 intentos x 600 s
  head -c 10485760 /dev/urandom > /tmp/direct-probe.bin 2>/dev/null
  for i in 1 2 3 4 5 6; do
    if timeout 300 rclone --config "$RCONF" copy /tmp/direct-probe.bin "${DEST}probe/" \
        --retries 2 --timeout 120s >>"$LOG" 2>&1; then
      timeout 120 rclone --config "$RCONF" delete "${DEST}probe/direct-probe.bin" >>"$LOG" 2>&1 || true
      rm -f /tmp/direct-probe.bin; echo "probe OK intento $i" | tee -a "$RES" "$LOG"; return 0
    fi
    echo "probe FAIL intento $i/6, duermo 600s" | tee -a "$RES" "$LOG"; sleep 600
  done
  rm -f /tmp/direct-probe.bin; return 1
}

copy_area() { # $1=nombre $2=ruta $3=modo (sudo|user)
  local name="$1" path="$2" mode="${3:-user}" sudo=""
  [ "$mode" = sudo ] && sudo="sudo"
  echo "=== AREA $name $path START $(date '+%F %T')" | tee -a "$RES" "$LOG"
  probe || { echo "area $name PROBE FALLO, se salta"; return 1; }
  # NOTA: rclone como root no lee la config de ec2-user; pasa --config explícito.
  $sudo rclone --config "$RCONF" copy "$path" "${DEST}$name/" \
    --checksum --copy-links --transfers 2 --checkers 4 --bwlimit 8M \
    --retries 10 --low-level-retries 8 --timeout 300s --stats 60s \
    --exclude '.aws/**' --exclude '.ssh/**' --exclude '**/.env*' \
    --exclude '**/*.pem' --exclude '**/*.key' --exclude '.gnupg/**' \
    --exclude '.kaggle/**' --exclude '.config/rclone/**' \
    --exclude '.docker/**' --exclude '.cloudflare/**' --exclude '.git-credentials' \
    >>"$LOG" 2>&1
  local copy_rc=$?
  timeout 3600 rclone --config "$RCONF" check "$path" "${DEST}$name/" --one-way >>"$LOG" 2>&1
  local check_rc=$?
  echo "area $name copy_rc=$copy_rc check_rc=$check_rc (0=MD5 OK)" | tee -a "$RES" "$LOG"
  return "$check_rc"
}

# /etc como ec2-user falla en archivos root-only: relanzar con sudo.
copy_area "etc" "/etc" "sudo"
copy_area "home" "/home/ec2-user" "user"
copy_area "root" "/root" "sudo"
copy_area "opt" "/opt" "sudo"
echo "DIRECT END $NODE $(date '+%F %T %Z')" | tee -a "$RES" "$LOG"
