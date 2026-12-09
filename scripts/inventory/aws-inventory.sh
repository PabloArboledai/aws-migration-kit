#!/bin/bash
# aws-inventory.sh — Inventario SOLO LECTURA de una cuenta AWS.
# No toca nada, no enciende nada, no crea nada. Salida: JSON + Markdown.
# Uso: ./aws-inventory.sh [--profile PERFIL] [--region us-east-2] [--out DIR]
# Origen: aws-inv-20261209.sh / aws-inv2-20261209.sh del rescate 2026-12-09
# (scripts/archive/2026-12-09-rescue/).
set -u
PROFILE="${AWS_PROFILE:-}"
REGION="${AWS_REGION:-us-east-2}"
OUT="${OUT_DIR:-./inventory-$(date +%Y%m%d)}"
mkdir -p "$OUT"
AWS=(aws --region "$REGION")
[ -n "$PROFILE" ] && AWS+=(--profile "$PROFILE")

q() { # q <nombre> <args...>: guarda JSON crudo + resume
  local name="$1"; shift
  if "${AWS[@]}" "$@" > "$OUT/$name.json" 2>"$OUT/$name.err"; then
    echo "OK   $name ($(wc -c < "$OUT/$name.json") B)"
  else
    echo "FAIL $name (ver $OUT/$name.err)"
  fi
}

echo "== inventario AWS region=$REGION perfil=${PROFILE:-default} $(date -u +%FT%TZ) =="
q instances       ec2 describe-instances
q volumes         ec2 describe-volumes
q snapshots       ec2 describe-snapshots --owner-ids self
q amis            ec2 describe-images --owners self
q eips            ec2 describe-addresses
q vpcs            ec2 describe-vpcs
q security-groups ec2 describe-security-groups
q s3-buckets      s3api list-buckets
q dynamodb-tables dynamodb list-tables
q rds-instances   rds describe-db-instances
q rds-snapshots   rds describe-db-snapshots
q lambda-functions lambda list-functions
q ecr-repos       ecr describe-repositories
q ecs-clusters    ecs list-clusters
q sqs-queues      sqs list-queues
q sns-topics      sns list-topics
q iam-roles       iam list-roles
q budgets         budgets describe-budgets --account-id "$(aws sts get-caller-identity --query Account --output text 2>/dev/null || echo '?')"
echo "== tamaños S3 por bucket (rclone size, puede tardar) =="
for b in $("${AWS[@]}" s3api list-buckets --query 'Buckets[].Name' --output text 2>/dev/null); do
  echo -n "$b: "
  "${AWS[@]}" s3api list-objects-v2 --bucket "$b" --query 'sum(Contents[].Size)' --output text 2>/dev/null || echo '?'
done | tee "$OUT/s3-sizes.txt"
echo "Inventario en $OUT"
