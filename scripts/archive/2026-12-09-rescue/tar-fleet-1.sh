#!/bin/bash
# Tar-pack fleet-1 -> Calamaro, piezas 3 GiB, directo desde fleet-1.
# Reemplaza al uploader archivo-por-archivo (93 h por overhead API).
# /etc NO se empaca: ya copiado archivo-por-archivo (copy_rc=0).
# Credenciales NUNCA se empacan en claro (misma exclusión que directo-fleet-1).
# Nada se borra del original. Solo rclone copy, nunca sync.
# Horas MST (America/Ciudad_Juarez).
set -u
export TZ=America/Ciudad_Juarez
WORK=/home/ec2-user/fleet1-tar-work
RCONF=/home/ec2-user/.config/rclone/rclone-mirror.conf
DEST="calamaro_andres:Backups_Cluster_Master/AWS-933399601356/2026-12-09_03-15-MST/fleet-1-tars/"
RESULTS="$WORK/results-tars.txt"
LOG="$WORK/tars.log"
mkdir -p "$WORK"
echo "TARS START $(date '+%F %T %Z')" | tee -a "$RESULTS" "$LOG"

EXCLUDES=(
  --exclude='*.pem' --exclude='*.key'
  --exclude='*/.env*' --exclude='.env*'
  --exclude='*/.aws/*' --exclude='*/.ssh/*' --exclude='*/.gnupg/*'
  --exclude='*/.kaggle/*' --exclude='*/.config/rclone/*'
  --exclude='*/.docker/*' --exclude='*/.cloudflare/*'
  --exclude='*/.telegram/*' --exclude='*/.openclaw/*' --exclude='*/.local/*'
  --exclude='*/fleet1-backup-work/*' --exclude='*/fleet1-tar-work/*'
  --exclude='*/.git-credentials'
)

probe() {
  # probe 10 MB a Calamaro, hasta 6 intentos x 300 s
  dd if=/dev/urandom of="$WORK/probe-10m.bin" bs=1M count=10 2>/dev/null
  for i in 1 2 3 4 5 6; do
    if timeout 300 rclone --config "$RCONF" copy "$WORK/probe-10m.bin" "${DEST}probe/" --retries 2 --timeout 120s >>"$LOG" 2>&1; then
      timeout 120 rclone --config "$RCONF" delete "${DEST}probe/probe-10m.bin" >>"$LOG" 2>&1
      echo "probe OK intento $i $(date '+%T')" | tee -a "$RESULTS" "$LOG"
      rm -f "$WORK/probe-10m.bin"
      return 0
    fi
    echo "probe FAIL intento $i $(date '+%T'), duermo 300s" | tee -a "$RESULTS" "$LOG"
    sleep 300
  done
  return 1
}

pack_area() {
  local name="$1" path="$2"  # path relativo a / , ej home/ec2-user
  local t0 t1 dt bytes parts speed
  t0=$(date +%s)
  echo "=== AREA $name /$path START $(date '+%F %T')" | tee -a "$RESULTS" "$LOG"
  # Empaca: tar -> zstd -3 (2 hilos) -> split 3 GiB
  sudo tar "${EXCLUDES[@]}" -cf - -C / "$path" 2>"$WORK/$name.tar.err" | zstd -3 -T2 2>>"$LOG" | split -b 3G -d - "$WORK/$name.tar.zst.part-"
  local tar_rc=${PIPESTATUS[0]}
  echo "area $name tar_rc=$tar_rc (0/1 OK; 1=archivos vivos que cambiaron) $(date '+%T')" | tee -a "$RESULTS" "$LOG"
  if [ "$tar_rc" -gt 1 ]; then
    echo "area $name FALLO tar rc=$tar_rc (fatal, tar truncado), se salta" | tee -a "$RESULTS" "$LOG"
    rm -f "$WORK/$name.tar.zst.part-"*
    return 1
  fi
  # Manifiesto sha256 por pieza
  (cd "$WORK" && sha256sum "$name.tar.zst.part-"* > "$name.sha256")
  bytes=$(du -cb "$WORK/$name.tar.zst.part-"* | tail -1 | cut -f1)
  parts=$(ls "$WORK/$name.tar.zst.part-"* | wc -l)
  echo "area $name piezas=$parts bytes_comprimidos=$bytes sha256_listo" | tee -a "$RESULTS" "$LOG"
  # Sube piezas + manifiesto
  if ! probe; then
    echo "area $name PROBE FALLO 6 intentos, se deja staging y se sigue" | tee -a "$RESULTS" "$LOG"
    return 1
  fi
  local u0 u1 udt
  u0=$(date +%s)
  timeout 14400 rclone --config "$RCONF" copy "$WORK" "$DEST" \
    --include "$name.tar.zst.part-*" --include "$name.sha256" \
    --checksum --transfers 4 --checkers 8 --bwlimit 0 \
    --retries 10 --low-level-retries 8 --timeout 300s --stats 60s >>"$LOG" 2>&1
  local copy_rc=$?
  u1=$(date +%s); udt=$((u1-u0))
  echo "area $name copy_rc=$copy_rc subida_s=${udt} bytes=$bytes" | tee -a "$RESULTS" "$LOG"
  # Verifica por hash (MD5 Drive vs local)
  timeout 3600 rclone --config "$RCONF" check "$WORK" "$DEST" --one-way \
    --include "$name.tar.zst.part-*" >>"$LOG" 2>&1
  local check_rc=$?
  echo "area $name check_rc=$check_rc (0=MD5 OK)" | tee -a "$RESULTS" "$LOG"
  # Velocidad y ETA
  t1=$(date +%s); dt=$((t1-t0))
  if [ "$udt" -gt 0 ]; then speed=$(awk "BEGIN{printf \"%.2f\", $bytes/$udt/1048576}"); else speed="n/a"; fi
  echo "area $name DONE dt_total_s=$dt subida_MB_s=$speed check_rc=$check_rc copy_rc=$copy_rc" | tee -a "$RESULTS" "$LOG"
  if [ "$check_rc" -eq 0 ] && [ "$copy_rc" -eq 0 ]; then
    rm -f "$WORK/$name.tar.zst.part-"*
    echo "area $name staging borrado tras verificar OK" | tee -a "$RESULTS" "$LOG"
    return 0
  else
    echo "area $name NO verificado, staging se conserva para reintento" | tee -a "$RESULTS" "$LOG"
    return 1
  fi
}

# /etc ya está en Drive archivo-por-archivo: no se re-empaca.
pack_area "home-ec2-user" "home/ec2-user"
pack_area "root" "root"
pack_area "docker-volumes" "var/lib/docker/volumes"
pack_area "opt" "opt"
pack_area "usr-local" "usr/local"

echo "TARS END $(date '+%F %T %Z')" | tee -a "$RESULTS" "$LOG"
