#!/bin/bash
# create-ebs-snapshots.sh — Snapshots EBS en FRÍO de todos los volúmenes.
# Blindaje rápido DENTRO de AWS: compra tiempo, pero NO es rescate
# (si la cuenta muere, el snapshot muere con ella).
# Uso: AWS_PROFILE=... ./create-ebs-snapshots.sh [--tag rescate-YYYY-MM-DD]
# Origen: snap-ebs-20261209.sh (rescate 2026-12-09). Evidencia real:
# 5/5 snapshots creados 02:36-02:49 MST, 150+150+150+200+150 GiB.
# El primer juego tardó 1-2 h en pasar pending -> completed.
set -u
TAG="${1:-rescate-$(date +%Y%m%d)}"
REGION="${AWS_REGION:-us-east-2}"
AWS=(aws --region "$REGION")
[ -n "${AWS_PROFILE:-}" ] && AWS+=(--profile "$AWS_PROFILE")
OUT="snapshots-$TAG.txt"
: > "$OUT"
echo "== snapshots EBS tag=$TAG $(date -u +%FT%TZ) ==" | tee -a "$OUT"
for vol in $("${AWS[@]}" ec2 describe-volumes --query 'Volumes[].VolumeId' --output text); do
  inst=$("${AWS[@]}" ec2 describe-instances --filters "Name=block-device-mapping.volume-id,Values=$vol" \
    --query 'Reservations[].Instances[].Tags[?Key==`Name`].Value | [0]' --output text 2>/dev/null)
  snap=$("${AWS[@]}" ec2 create-snapshot --volume-id "$vol" \
    --description "$TAG ${inst:-$vol}" \
    --tag-specifications "ResourceType=snapshot,Tags=[{Key=Name,Value=$TAG-${inst:-$vol}},{Key=Rescue,Value=$TAG}]" \
    --query 'SnapshotId' --output text)
  echo "$vol (${inst:-?}) -> $snap" | tee -a "$OUT"
done
echo "Esperando completed (puede tardar 1-2 h)..." | tee -a "$OUT"
while read -r snap; do
  [ -n "$snap" ] && "${AWS[@]}" ec2 wait snapshot-completed --snapshot-ids "$snap" && echo "$snap completed" | tee -a "$OUT"
done < <(awk '{print $NF}' "$OUT" | grep '^snap-')
echo "Listo. Resultados en $OUT — ahora exporta el contenido FUERA de AWS."
