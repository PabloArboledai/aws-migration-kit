#!/bin/bash
# S3 -> calamaro_andres DATED (esta tarea, trabajador copia S3 2026-12-09 03:15 MST)
# Transporte: fleet-4 (HP One no da abasto: SSH con timeouts, load ~160-188).
# Streaming S3->Drive, SIN staging en disco (fleet-4: log/results solo en
# /dev/shm = RAM, nada en disco). NO borra nada en origen ni destino.
# Perfil daniela-rclone (IAM daniela-automation; el rol SSM de fleet-4 da 403).
# Destino: calamaro_andres:Backups_Cluster_Master/AWS-933399601356/2026-12-09_03-15-MST/S3/<bucket>/
# Log: /dev/shm/s3-dated.log  Resultados: /dev/shm/s3-dated.results
export AWS_PROFILE=daniela-rclone
export AWS_CONFIG_FILE="$HOME/.aws/config"
export AWS_SHARED_CREDENTIALS_FILE="$HOME/.aws/credentials"
export AWS_PAGER=""
S3=":s3,provider=AWS,env_auth=true,region=us-east-2"
CFG="$HOME/.config/rclone/rclone-mirror.conf"
DST="calamaro_andres:Backups_Cluster_Master/AWS-933399601356/2026-12-09_03-15-MST/S3"
LOG="/dev/shm/s3-dated.log"
RES="/dev/shm/s3-dated.results"
echo "INICIO S3-DATED $(TZ=America/Ciudad_Juarez date '+%F %T %Z') perfil daniela-rclone via fleet-4" | tee -a "$LOG"
copy_bucket() {
  local bucket="$1"; local copy_timeout="${2:-14400}"; local check_timeout="${3:-900}"
  echo "== bucket $bucket inicio $(TZ=America/Ciudad_Juarez date '+%F %T %Z') ==" | tee -a "$LOG"
  timeout "$copy_timeout" rclone copy --config "$CFG" --checksum --bwlimit 15M --transfers 2 --checkers 4 \
    --retries 3 --low-level-retries 5 --timeout 300s --stats 300s --drive-stop-on-upload-limit \
    "$S3:$bucket/" "$DST/$bucket/" >> "$LOG" 2>&1
  local rc=$?
  echo "rclone copy rc=$rc $bucket $(TZ=America/Ciudad_Juarez date '+%F %T %Z')" | tee -a "$LOG"
  if [ "$rc" -ne 0 ]; then echo "$bucket FAIL copy_rc=$rc" >> "$RES"; return 1; fi
  timeout "$check_timeout" rclone check --config "$CFG" --one-way "$S3:$bucket/" "$DST/$bucket/" >> "$LOG" 2>&1
  local crc=$?
  echo "rclone check rc=$crc $bucket $(TZ=America/Ciudad_Juarez date '+%F %T %Z')" | tee -a "$LOG"
  if [ "$crc" -eq 0 ]; then echo "$bucket OK check=0" >> "$RES"; else echo "$bucket COPIED check_rc=$crc" >> "$RES"; fi
  return 0
}
copy_bucket "daniela-free-fleet-sessions-933399601356"
sleep 120
copy_bucket "daniela-repl-test-933399601356-use2"
sleep 120
copy_bucket "account-factory-artifacts-933399601356"
sleep 120
copy_bucket "account-factory-artifacts-replica-933399601356"
sleep 120
copy_bucket "daniela-cloudtrail-logs-933399601356" 14400 1800
sleep 120
copy_bucket "daniela-fleet-deploy-933399601356" 14400 1800
sleep 120
copy_bucket "ha-backups-daniela" 14400 1800
sleep 120
copy_bucket "daniela-free-fleet-backups-933399601356" 43200 3600
sleep 120
echo "== medir daniela-civercode-backup antes de copiar ==" | tee -a "$LOG"
timeout 1800 rclone --config "$CFG" size "$S3:daniela-civercode-backup-933399601356/" 2>&1 | tee -a "$LOG"
copy_bucket "daniela-civercode-backup-933399601356" 43200 3600
echo "FIN S3-DATED $(TZ=America/Ciudad_Juarez date '+%F %T %Z')" | tee -a "$LOG"
cat "$RES" | tee -a "$LOG"
