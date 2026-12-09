#!/bin/bash
# S3 -> calamaro_andres (2a pasada, desde HP One con perfil daniela-rclone)
# Cubre los buckets que el rol SSM de fleet-4 NO puede leer (403 ListBucket).
# fleet-4 copia en paralelo free-fleet-backups + fleet-deploy; rclone --checksum
# hace que los solapes se salten sin re-subir. NO borra nada en origen.
# Log: /home/miguel/s3-calamaro-hpone.log  Resultados: /home/miguel/s3-calamaro-hpone.results
export AWS_PROFILE=daniela-rclone
export AWS_PAGER=""
S3=":s3,provider=AWS,env_auth=true,region=us-east-2"
CFG="/home/miguel/.config/rclone/rclone.conf"
DST="calamaro_andres:Backups_Cluster_Master/AWS/s3"
LOG="/home/miguel/s3-calamaro-hpone.log"
RES="/home/miguel/s3-calamaro-hpone.results"
echo "INICIO S3-CALAMARO-HPONE $(TZ=America/Ciudad_Juarez date '+%F %T %Z')" | tee -a "$LOG"
copy_bucket() {
  local bucket="$1"
  echo "== bucket $bucket inicio $(TZ=America/Ciudad_Juarez date '+%F %T %Z') ==" | tee -a "$LOG"
  timeout 180 rclone size "$S3:$bucket/" 2>/dev/null | tee -a "$LOG"
  timeout 14400 rclone copy --config "$CFG" --checksum --bwlimit 15M --transfers 4 --checkers 8 \
    --retries 3 --low-level-retries 5 --timeout 300s --stats 300s \
    "$S3:$bucket/" "$DST/$bucket/" >> "$LOG" 2>&1
  local rc=$?
  echo "rclone rc=$rc $bucket" | tee -a "$LOG"
  if [ "$rc" -ne 0 ]; then echo "$bucket FAIL rclone_rc=$rc" >> "$RES"; return 1; fi
  timeout 900 rclone check --config "$CFG" --one-way "$S3:$bucket/" "$DST/$bucket/" >> "$LOG" 2>&1
  local crc=$?
  echo "rclone check rc=$crc $bucket" | tee -a "$LOG"
  if [ "$crc" -eq 0 ]; then echo "$bucket OK check=0" >> "$RES"; else echo "$bucket COPIED check_rc=$crc" >> "$RES"; fi
  return 0
}
copy_bucket "ha-backups-daniela"
sleep 300
copy_bucket "daniela-free-fleet-sessions-933399601356"
sleep 300
copy_bucket "daniela-cloudtrail-logs-933399601356"
sleep 300
copy_bucket "daniela-repl-test-933399601356-use2"
sleep 300
copy_bucket "account-factory-artifacts-933399601356"
sleep 300
copy_bucket "account-factory-artifacts-replica-933399601356"
sleep 300
copy_bucket "daniela-civercode-backup-933399601356"
echo "FIN S3-CALAMARO-HPONE $(TZ=America/Ciudad_Juarez date '+%F %T %Z')" | tee -a "$LOG"
cat "$RES" | tee -a "$LOG"
