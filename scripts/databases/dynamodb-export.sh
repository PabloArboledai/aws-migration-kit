#!/bin/bash
# dynamodb-export.sh — Export de tablas DynamoDB a Drive, con MD5.
# Dos vías (usa ambas: el export S3 es el oficial, el scan JSONL es el
# portable que se puede restaurar en cualquier cuenta):
#  1. Export a S3 (PITR): aws dynamodb export-table-to-point-in-time
#  2. Scan completo a JSONL + gzip + rclone a Drive con MD5 local=Drive
# Evidencia 2026-12-09 (03:18 MST, fleet-4):
#  muse-conversations 165.961 ítems, scan 154.498.873 B, .gz 5.234.482 B,
#  MD5 8a5ee075037463b37c08f24450038503 local=Drive ✓
#  fleet-comms-bus 0 ítems, .gz 105 B, MD5 1f6dfeedfa76ac2fa77711eb57684c79 ✓
# Uso: DEST='calamaro_andres:Backups_Cluster_Master/AWS/dynamodb/2026-12-09' ./dynamodb-export.sh [tabla...]
set -u
REGION="${AWS_REGION:-us-east-2}"
DEST="${DEST:-}"
[ -z "$DEST" ] && { echo "Falta DEST"; exit 2; }
RCONF="${RCLONE_CONFIG:-$HOME/.config/rclone/rclone-mirror.conf}"
AWS=(aws --region "$REGION")
[ -n "${AWS_PROFILE:-}" ] && AWS+=(--profile "$AWS_PROFILE")
TABLES="${*:-$("${AWS[@]}" dynamodb list-tables --query 'TableNames[]' --output text)}"
WORK="${WORK:-$HOME/dynamodb-export}"; mkdir -p "$WORK"
for t in $TABLES; do
  echo "== tabla $t $(date -u +%FT%TZ) =="
  "${AWS[@]}" dynamodb describe-table --table-name "$t" > "$WORK/$t.describe.json"
  "${AWS[@]}" dynamodb scan --table-name "$t" --output json > "$WORK/$t.scan.json" \
    || echo "tabla $t scan rc=$? (tablas grandes: usa export-to-point-in-time)"
  gzip -kf "$WORK/$t.scan.json"
  md5sum "$WORK/$t.scan.json.gz" | tee "$WORK/$t.scan.json.gz.md5"
  rclone --config "$RCONF" copy "$WORK/$t.scan.json.gz" "$DEST/" --checksum --retries 5
  rclone --config "$RCONF" copy "$WORK/$t.describe.json" "$DEST/" --checksum --retries 5
  got=$(rclone --config "$RCONF" md5sum "$DEST/$t.scan.json.gz" 2>/dev/null | awk '{print $1}')
  exp=$(awk '{print $1}' "$WORK/$t.scan.json.gz.md5")
  [ "$got" = "$exp" ] && echo "tabla $t MD5 OK $got" || echo "tabla $t MD5 DIFIERE got=$got exp=$exp"
done
