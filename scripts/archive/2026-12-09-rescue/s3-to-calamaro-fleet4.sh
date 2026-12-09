#!/bin/bash
# S3 (cuenta Daniela) -> calamaro_andres:Backups_Cluster_Master/AWS/s3/
# Streaming rclone S3->Drive, SIN staging en disco (fleet-4 solo tiene ~41 GiB libres).
# Sin borrar nada en origen. bwlimit 20M, pausa 300 s entre buckets.
# Log: /home/ec2-user/fleet4-backup-work/s3-calamaro.log
# Resultados: /home/ec2-user/fleet4-backup-work/results-s3-calamaro.txt
S3=":s3,provider=AWS,env_auth=true,region=us-east-2"
CFG="$HOME/.config/rclone/rclone-mirror.conf"
DST="calamaro_andres:Backups_Cluster_Master/AWS/s3"
WORK="$HOME/fleet4-backup-work"
LOG="$WORK/s3-calamaro.log"
RES="$WORK/results-s3-calamaro.txt"
echo "INICIO S3-CALAMARO $(TZ=America/Ciudad_Juarez date '+%F %T %Z')" | tee -a "$LOG"
copy_bucket() {
  local bucket="$1"
  echo "== bucket $bucket inicio $(TZ=America/Ciudad_Juarez date '+%F %T %Z') ==" | tee -a "$LOG"
  timeout 120 rclone size "$S3:$bucket/" 2>/dev/null | tee -a "$LOG"
  timeout 14400 rclone copy --config "$CFG" --checksum --bwlimit 20M --transfers 4 --checkers 8 \
    --retries 3 --low-level-retries 5 --timeout 300s --stats 300s \
    "$S3:$bucket/" "$DST/$bucket/" >> "$LOG" 2>&1
  local rc=$?
  echo "rclone rc=$rc $bucket" | tee -a "$LOG"
  if [ "$rc" -ne 0 ]; then echo "$bucket FAIL rclone_rc=$rc" >> "$RES"; return 1; fi
  timeout 600 rclone check --config "$CFG" --one-way "$S3:$bucket/" "$DST/$bucket/" >> "$LOG" 2>&1
  local crc=$?
  echo "rclone check rc=$crc $bucket" | tee -a "$LOG"
  if [ "$crc" -eq 0 ]; then echo "$bucket OK check=0" >> "$RES"; else echo "$bucket COPIED check_rc=$crc" >> "$RES"; fi
  return 0
}
copy_bucket "ha-backups-daniela"
sleep 300
copy_bucket "daniela-free-fleet-sessions-933399601356"
sleep 300
copy_bucket "daniela-fleet-deploy-933399601356"
sleep 300
copy_bucket "account-factory-artifacts-933399601356"
sleep 300
copy_bucket "account-factory-artifacts-replica-933399601356"
sleep 300
copy_bucket "daniela-cloudtrail-logs-933399601356"
sleep 300
copy_bucket "daniela-repl-test-933399601356-use2"
sleep 300
copy_bucket "daniela-free-fleet-backups-933399601356"
sleep 300
copy_bucket "daniela-civercode-backup-933399601356"
echo "FIN S3-CALAMARO $(TZ=America/Ciudad_Juarez date '+%F %T %Z')" | tee -a "$LOG"
cat "$RES" | tee -a "$LOG"
