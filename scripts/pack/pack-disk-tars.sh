#!/bin/bash
# pack-disk-tars.sh — Empaca un disco en tars zstd partidos, reanudables.
# ESTE es el cambio que mata las 93 h: archivo por archivo, rclone hace
# una llamada API por archivo (~50 arch/min con transfers=1); un tar de
# 3 GiB sube a MB/s en una sola llamada. fleet-1: 280.591 archivos,
# 32,2 GiB -> ~93 h archivo por archivo; en tars, horas.
# Uso: ./pack-disk-tars.sh --node fleet-1 --dest 'remote:Backups_Cluster_Master/AWS'
# Origen: tar-fleet-1.sh (rescate 2026-12-09), generalizado.
# Reglas: piezas 3 GiB, sha256 por pieza, probe antes de subir, verificación
# MD5 tras subir, staging se borra SOLO si check_rc=0. Nada se borra del
# original. Credenciales NUNCA se empacan (ver EXCLUDES).
set -u
export TZ=America/Ciudad_Juarez
NODE="${NODE:-fleet-1}"
DEST="${DEST:-}"
RCONF="${RCLONE_CONFIG:-$HOME/.config/rclone/rclone-mirror.conf}"
WORK="${WORK:-$HOME/${NODE}-tar-work}"
PART_GB="${PART_GB:-3}"
[ -z "$DEST" ] && { echo "Falta --dest o DEST (remoto Drive destino)"; exit 2; }
while [ $# -gt 0 ]; do case "$1" in
  --node) NODE="$2"; shift 2;; --dest) DEST="$2"; shift 2;;
  --work) WORK="$2"; shift 2;; --part-gb) PART_GB="$2"; shift 2;; *) shift;;
esac; done
DEST="${DEST%/}/$NODE-tars/"
RESULTS="$WORK/results-tars.txt"; LOG="$WORK/tars.log"
mkdir -p "$WORK"
echo "TARS START $NODE $(date '+%F %T %Z')" | tee -a "$RESULTS" "$LOG"

EXCLUDES=(
  --exclude='*.pem' --exclude='*.key'
  --exclude='*/.env*' --exclude='.env*'
  --exclude='*/.aws/*' --exclude='*/.ssh/*' --exclude='*/.gnupg/*'
  --exclude='*/.kaggle/*' --exclude='*/.config/rclone/*'
  --exclude='*/.docker/*' --exclude='*/.cloudflare/*' --exclude='*/.cloudflared/*'
  --exclude='*/.telegram/*' --exclude='*/.openclaw/*' --exclude='*/.local/*'
  --exclude='*/.git-credentials' --exclude='*/.config/*'
  --exclude="*/${NODE}-tar-work/*" --exclude='*/fleet*-backup-work/*'
)

probe() {
  dd if=/dev/urandom of="$WORK/probe-10m.bin" bs=1M count=10 2>/dev/null
  for i in 1 2 3 4 5 6; do
    if timeout 300 rclone --config "$RCONF" copy "$WORK/probe-10m.bin" "${DEST}probe/" \
        --retries 2 --timeout 120s >>"$LOG" 2>&1; then
      timeout 120 rclone --config "$RCONF" delete "${DEST}probe/probe-10m.bin" >>"$LOG" 2>&1 || true
      echo "probe OK intento $i $(date '+%T')" | tee -a "$RESULTS" "$LOG"
      rm -f "$WORK/probe-10m.bin"; return 0
    fi
    echo "probe FAIL intento $i, duermo 300s" | tee -a "$RESULTS" "$LOG"; sleep 300
  done
  return 1
}

pack_area() { # $1=nombre $2=ruta relativa a /
  local name="$1" path="$2" t0 u0 udt bytes parts speed tar_rc copy_rc check_rc
  t0=$(date +%s)
  echo "=== AREA $name /$path START $(date '+%F %T')" | tee -a "$RESULTS" "$LOG"
  sudo tar "${EXCLUDES[@]}" -cf - -C / "$path" 2>"$WORK/$name.tar.err" \
    | zstd -3 -T2 2>>"$LOG" | split -b "${PART_GB}G" -d - "$WORK/$name.tar.zst.part-"
  tar_rc=${PIPESTATUS[0]}
  echo "area $name tar_rc=$tar_rc (0/1 OK; 1=archivos vivos que cambiaron)" | tee -a "$RESULTS" "$LOG"
  if [ "$tar_rc" -gt 1 ]; then
    echo "area $name FALLO tar rc=$tar_rc, se salta" | tee -a "$RESULTS" "$LOG"
    rm -f "$WORK/$name.tar.zst.part-"*; return 1
  fi
  (cd "$WORK" && sha256sum "$name.tar.zst.part-"* > "$name.sha256")
  bytes=$(du -cb "$WORK/$name.tar.zst.part-"* | tail -1 | cut -f1)
  parts=$(ls "$WORK/$name.tar.zst.part-"* | wc -l)
  probe || { echo "area $name PROBE FALLO, staging conservado"; return 1; }
  u0=$(date +%s)
  timeout 14400 rclone --config "$RCONF" copy "$WORK" "$DEST" \
    --include "$name.tar.zst.part-*" --include "$name.sha256" \
    --checksum --transfers 4 --checkers 8 --bwlimit 0 \
    --retries 10 --low-level-retries 8 --timeout 300s --stats 60s >>"$LOG" 2>&1
  copy_rc=$?; udt=$(( $(date +%s) - u0 ))
  timeout 3600 rclone --config "$RCONF" check "$WORK" "$DEST" --one-way \
    --include "$name.tar.zst.part-*" >>"$LOG" 2>&1
  check_rc=$?
  speed=$(awk "BEGIN{printf \"%.2f\", $bytes/$udt/1048576}" 2>/dev/null || echo n/a)
  echo "area $name DONE piezas=$parts bytes=$bytes copy_rc=$copy_rc check_rc=$check_rc MB_s=$speed" | tee -a "$RESULTS" "$LOG"
  if [ "$check_rc" -eq 0 ] && [ "$copy_rc" -eq 0 ]; then
    rm -f "$WORK/$name.tar.zst.part-*"
    echo "area $name staging borrado tras verificar OK" | tee -a "$RESULTS" "$LOG"; return 0
  fi
  echo "area $name NO verificado, staging conservado para reintento" | tee -a "$RESULTS" "$LOG"; return 1
}

# Áreas por defecto (ajusta a tu nodo; /etc va archivo por archivo aparte,
# tiene cientos de symlinks que rclone salta y no vale empacar).
pack_area "home-ec2-user" "home/ec2-user"
pack_area "root" "root"
pack_area "docker-volumes" "var/lib/docker/volumes"
pack_area "opt" "opt"
pack_area "usr-local" "usr/local"
echo "TARS END $NODE $(date '+%F %T %Z')" | tee -a "$RESULTS" "$LOG"
