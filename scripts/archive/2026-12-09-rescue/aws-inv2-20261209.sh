#!/bin/bash
# Segunda pasada solo lectura: Budgets + tamanos S3 por bucket (tope 280 s c/u).
P=daniela-rclone
export AWS_PAGER=""
echo "INICIO SEGUNDA PASADA $(TZ=America/Ciudad_Juarez date '+%F %T %Z')"
echo "===== BUDGETS ====="
timeout 240 aws --profile "$P" --no-cli-pager budgets describe-budgets --account-id 933399601356 --output json 2>&1
echo "rc=$?"
for b in $(timeout 120 aws --profile "$P" --no-cli-pager s3api list-buckets --query 'Buckets[].Name' --output text 2>/dev/null); do
  echo "===== S3SIZE $b ====="
  echo "inicio: $(TZ=America/Ciudad_Juarez date '+%F %T %Z')"
  timeout 280 aws --profile "$P" --no-cli-pager s3 ls "s3://$b" --recursive --summarize 2>&1 | grep -E "Total Objects|Total Size" ; echo "grep_rc=$? (0=con totales, 1=sin totales/timeout)"
  echo "fin: $(TZ=America/Ciudad_Juarez date '+%F %T %Z')"
done
echo "FIN SEGUNDA PASADA $(TZ=America/Ciudad_Juarez date '+%F %T %Z')"
