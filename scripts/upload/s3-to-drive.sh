#!/bin/bash
# s3-to-drive.sh — Copia TODOS los buckets S3 a Drive, reanudable.
# Uso: AWS_PROFILE=... DEST='calamaro_andres:Backups_Cluster_Master/AWS-.../S3' ./s3-to-drive.sh [bucket...]
# Sin argumentos: todos los buckets de la cuenta.
# Lecciones 2026-12-09:
# - El rol de instancia EC2 (env_auth=true) da 403 sin s3:ListBucket.
#   Usa AWS_PROFILE con permisos y verifica ANTES:
#   AWS_PROFILE=... rclone size :s3,provider=AWS,env_auth=true,region=us-east-2:<bucket>/
# - El bucket grande (648,8 GiB) tarda ~12 h a 15 MB/s; el límite de
#   Drive es 750 GB/día por cuenta. No lo lances en paralelo a otros
#   uploaders grandes: un solo escritor a la vez.
# - CloudTrail crece en vivo: el check dará diferencias por digests
#   nuevos. Es carrera con escrituras vivas, no pérdida.
# - No dupliques: dos copias del mismo bucket a dos rutas distintas
#   gastan cuota y ancho de banda. Una sola ruta canónica.
set -u
REGION="${AWS_REGION:-us-east-2}"
DEST="${DEST:-}"
[ -z "$DEST" ] && { echo "Falta DEST"; exit 2; }
RCONF="${RCLONE_CONFIG:-$HOME/.config/rclone/rclone-mirror.conf}"
AWS=(aws --region "$REGION")
[ -n "${AWS_PROFILE:-}" ] && AWS+=(--profile "$AWS_PROFILE")
BUCKETS="${*:-$("${AWS[@]}" s3api list-buckets --query 'Buckets[].Name' --output text)}"
for b in $BUCKETS; do
  echo "== bucket $b $(date -u +%FT%TZ) =="
  rclone --config "$RCONF" copy ":s3,provider=AWS,env_auth=true,region=$REGION:$b/" \
    "$DEST/$b/" --checksum --transfers 1 --checkers 4 --bwlimit 10M \
    --retries 10 --low-level-retries 8 --timeout 300s --stats 60s \
    --log-file "s3-$b.log" || echo "bucket $b copy_rc=$? (reintentar, es reanudable)"
  rclone --config "$RCONF" check ":s3,provider=AWS,env_auth=true,region=$REGION:$b/" \
    "$DEST/$b/" --one-way --log-file "s3-$b-check.log" \
    && echo "bucket $b CHECK OK" || echo "bucket $b CHECK rc=$? (revisar log)"
done
echo "S3 DONE $(date -u +%FT%TZ)"
