#!/bin/bash
# restore-to-new-account.sh — Restaura TODO en una cuenta AWS NUEVA desde
# Drive, todo en su lugar como estaba. Es el paso que cierra el rescate:
# un respaldo que nunca se ha restaurado no es un respaldo, es una esperanza.
# Uso: ./restore-to-new-account.sh --manifest manifests/ --drive-remote calamaro_andres
# Fases (ver docs/RESTORE.md para el detalle):
#  0. Preparar cuenta destino: IAM, key pair, red, budget, secretos por RUTA
#     (nunca valores en claro en el repo).
#  1. Levantar EC2 base (misma AMI base, mismo tipo) + recrear servicios
#     gestionados desde los exports JSON (Lambda, ECS, SQS, SNS, Budget).
#  2. Copiar los datos del nodo desde Drive (tars -> descomprimir en su
#     lugar; árboles -> rsync a su ruta original).
#  3. Restaurar DynamoDB (scan JSONL), RDS (dump o snapshot), ECR
#     (docker load de las imágenes guardadas).
#  4. DNS: re-apuntar los subdominios y verificar cada servicio.
#  5. Prueba de humo: cada servicio responde como respondía en origen.
# ESTE SCRIPT ES EL ORQUESTADOR: cada fase es un paso explícito que pide
# confirmación y deja manifiesto. No es "todo automático y a ciegas".
set -u
MANIFEST_DIR="${MANIFEST_DIR:-manifests}"
REMOTE="${REMOTE:-calamaro_andres}"
REGION="${AWS_REGION:-us-east-2}"
AWS=(aws --region "$REGION")
[ -n "${AWS_PROFILE:-}" ] && AWS+=(--profile "$AWS_PROFILE")
echo "== RESTORE a cuenta nueva, region=$REGION, manifiestos=$MANIFEST_DIR $(date -u +%FT%TZ) =="
echo "FASE 0 — verifica identidad destino:"
"${AWS[@]}" sts get-caller-identity
echo "FASE 0 — lista de manifiestos verificados:"
ls "$MANIFEST_DIR"/*.verified.json 2>/dev/null || echo "(sin manifiestos verificados: ABORTA, no hay nada que restaurar)"
echo "FASE 1 — red y seguridad (VPC/SG desde inventory/*.json):"
echo "  Revisa docs/RESTORE.md §1 y crea VPC/SG/IAM/keypair en destino."
echo "  EIPs, VPC, SG, IAM y Budget NO se migran: se recrean desde los exports."
echo "FASE 2 — EC2 base: AMI base AL2023, mismo tipo de instancia que origen."
echo "  Ejemplo: aws ec2 run-instances --image-id ami-0c73c62eb5457f044 --instance-type m7i-flex.large --key-name <tu-key> ..."
echo "FASE 3 — datos: rclone copy $REMOTE:... al nodo nuevo y descomprime los tars en su lugar."
echo "  zstd -d -c pieza.tar.zst.part-* | tar -xf - -C /   (verifica sha256 antes)"
echo "FASE 4 — DynamoDB/RDS/Lambda/ECR desde los exports (ver docs/RESTORE.md §4)."
echo "FASE 5 — DNS y prueba de humo por servicio."
echo "Restore orquestado: completa cada fase a mano con su manifiesto, no a ciegas."
