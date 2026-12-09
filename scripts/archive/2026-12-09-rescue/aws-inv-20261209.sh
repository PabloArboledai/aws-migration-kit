#!/bin/bash
# Inventario AWS solo lectura — 2026-12-09, perfil daniela-rclone, region us-east-2 (del perfil).
# Escribe todo a stdout (redirigido a /tmp/aws-inv-20261209.out en HP One).
# Cada llamada con timeout propio; si una se cuelga, se anota y se sigue.
P=daniela-rclone
export AWS_PAGER=""
run() {
  local label="$1"; shift
  echo "===== $label ====="
  echo "inicio: $(TZ=America/Ciudad_Juarez date '+%F %T %Z')"
  timeout 240 aws --profile "$P" --no-cli-pager "$@" 2>&1
  echo "rc=$? fin: $(TZ=America/Ciudad_Juarez date '+%F %T %Z')"
  echo
}
echo "INICIO INVENTARIO AWS $(TZ=America/Ciudad_Juarez date '+%F %T %Z') perfil=$P"
run STS sts get-caller-identity --output json
ACCT=$(timeout 120 aws --profile "$P" --no-cli-pager sts get-caller-identity --query Account --output text 2>/dev/null)
echo "ACCT=$ACCT"
run FREETIER freetier get-account-plan-state --output json
run EC2-INSTANCES ec2 describe-instances --output json
run EC2-VOLUMES ec2 describe-volumes --output json
run EC2-SNAPSHOTS ec2 describe-snapshots --owner-ids self --output json
run EC2-IMAGES ec2 describe-images --owners self --output json
run S3-BUCKETS s3api list-buckets --output json
echo "===== S3-PER-BUCKET ====="
for b in $(timeout 120 aws --profile "$P" --no-cli-pager s3api list-buckets --query 'Buckets[].Name' --output text 2>/dev/null); do
  echo "--- bucket: $b ---"
  timeout 120 aws --profile "$P" --no-cli-pager s3 ls "s3://$b" --recursive --summarize 2>&1 | tail -n 8
  echo "rc=$?"
done
echo
run DYNAMODB dynamodb list-tables --output json
run RDS rds describe-db-instances --output json
run LAMBDA lambda list-functions --output json
run ECR ecr describe-repositories --output json
run ECS ecs list-clusters --output json
run SQS sqs list-queues --output json
run SNS sns list-topics --output json
if [ -n "$ACCT" ]; then
  run BUDGETS budgets describe-budgets --account-id "$ACCT" --output json
else
  echo "===== BUDGETS ===== SIN ACCT, no se pudo determinar account-id"
fi
echo "FIN INVENTARIO AWS $(TZ=America/Ciudad_Juarez date '+%F %T %Z')"
