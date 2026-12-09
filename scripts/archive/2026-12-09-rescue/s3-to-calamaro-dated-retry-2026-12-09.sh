#!/bin/bash
# REINTENTO (2a pasada) — solo los 3 buckets parciales por 429 de Drive.
# NO lanzar en paralelo al script principal (s3-dated.sh): suma carga Drive
# durante la tormenta 429. Lanzar CUANDO el principal termine (grande +
# civercode) o cuando los 429 aflojen. rclone copy --checksum es reanudable:
# salta lo ya copiado y trae solo lo faltante.
# Log: /dev/shm/s3-dated-retry.log  Resultados: /dev/shm/s3-dated-retry.results
export AWS_PROFILE=daniela-rclone
export AWS_CONFIG_FILE="$HOME/.aws/config"
export AWS_SHARED_CREDENTIALS_FILE="$HOME/.aws/credentials"
export AWS_PAGER=""
S3=":s3,provider=AWS,env_auth=true,region=us-east-2"
CFG="$HOME/.config/rclone/rclone-mirror.conf"
DST="calamaro_andres:Backups_Cluster_Master/AWS-933399601356/2026-12-09_03-15-MST/S3"
LOG="/dev/shm/s3-dated-retry.log"
RES="/dev/shm/s3-dated-retry.results"
echo "INICIO S3-DATED-RETRY $(TZ=America/Ciudad_Juarez date '+%F %T %Z')" | tee -a "$LOG"
retry_bucket() {
  local bucket="$1"
  echo "== bucket $bucket inicio $(TZ=America/Ciudad_Juarez date '+%F %T %Z') ==" | tee -a "$LOG"
  timeout 14400 rclone copy --config "$CFG" --checksum --bwlimit 10M --transfers 1 --checkers 2 \
    --retries 5 --low-level-retries 10 --timeout 300s --stats 300s --drive-stop-on-upload-limit \
    "$S3:$bucket/" "$DST/$bucket/" >> "$LOG" 2>&1
  local rc=$?
  echo "rclone copy rc=$rc $bucket $(TZ=America/Ciudad_Juarez date '+%F %T %Z')" | tee -a "$LOG"
  if [ "$rc" -ne 0 ]; then echo "$bucket FAIL copy_rc=$rc" >> "$RES"; return 1; fi
  timeout 1800 rclone check --config "$CFG" --one-way "$S3:$bucket/" "$DST/$bucket/" >> "$LOG" 2>&1
  local crc=$?
  echo "rclone check rc=$crc $bucket $(TZ=America/Ciudad_Juarez date '+%F %T %Z')" | tee -a "$LOG"
  if [ "$crc" -eq 0 ]; then echo "$bucket OK check=0" >> "$RES"; else echo "$bucket COPIED check_rc=$crc" >> "$RES"; fi
  return 0
}
retry_bucket "daniela-cloudtrail-logs-933399601356"
sleep 300
retry_bucket "daniela-fleet-deploy-933399601356"
sleep 300
retry_bucket "ha-backups-daniela"
echo "FIN S3-DATED-RETRY $(TZ=America/Ciudad_Juarez date '+%F %T %Z')" | tee -a "$LOG"
cat "$RES" | tee -a "$LOG"
