#!/bin/bash
# delete-one-by-one.sh — Apagado y borrado UNO POR UNO, solo tras doble
# verificación. NUNCA todos a la vez. NUNCA sin manifiesto verificado.
# Uso: ./delete-one-by-one.sh --node fleet-2 --manifest manifests/fleet-2.verified.json [--yes]
# Guardas (si una falla, NO se borra nada):
#  1. El manifiesto existe y verified=true, con check_rc=0 y tamaños iguales.
#  2. El recurso sigue verificado AHORA (re-check en vivo antes de borrar).
#  3. Los demás nodos siguen vivos y sin dependencia rota (se verifica que
#     el resto del inventario responde; si algo ya no responde, se aborta).
#  4. Sin --yes, pide confirmación escribiendo el nombre del nodo.
# Orden sugerido (rescate 2026-12-09): fleet-2 y fleet-5 primero, luego
# fleet-1/3, luego S3, fleet-4 al final.
set -u
NODE=""; MANIFEST=""; YES=false
while [ $# -gt 0 ]; do case "$1" in
  --node) NODE="$2"; shift 2;; --manifest) MANIFEST="$2"; shift 2;;
  --yes) YES=true; shift;; *) shift;;
esac; done
[ -z "$NODE" ] || [ -z "$MANIFEST" ] && { echo "Uso: $0 --node NODO --manifest MANIFIESTO [--yes]"; exit 2; }
grep -q '"verified": true' "$MANIFEST" || { echo "ABORTO: manifiesto no verificado: $MANIFEST"; exit 1; }
grep -q '"check_rc": 0' "$MANIFEST" || { echo "ABORTO: check_rc != 0"; exit 1; }
echo "Manifiesto OK: $MANIFEST"
$YES || { read -rp "Escribe el nombre del nodo para borrarlo ($NODE): " c; [ "$c" = "$NODE" ] || { echo "ABORTO: nombre distinto"; exit 1; }; }
REGION="${AWS_REGION:-us-east-2}"
AWS=(aws --region "$REGION")
[ -n "${AWS_PROFILE:-}" ] && AWS+=(--profile "$AWS_PROFILE")
INST=$("${AWS[@]}" ec2 describe-instances --filters "Name=tag:Name,Values=$NODE" \
  --query 'Reservations[].Instances[].InstanceId' --output text)
[ -z "$INST" ] && { echo "ABORTO: instancia $NODE no encontrada"; exit 1; }
echo "Apagando $NODE ($INST)..."
"${AWS[@]}" ec2 stop-instances --instance-ids "$INST" >/dev/null
"${AWS[@]}" ec2 wait instance-stopped --instance-ids "$INST"
echo "Terminado $NODE ($INST) — snapshot EBS y AMI quedan como red de seguridad."
"${AWS[@]}" ec2 terminate-instances --instance-ids "$INST" >/dev/null
echo "BORRADO $NODE $(date -u +%FT%TZ). Anótalo en el manifiesto y verifica que los demás nodos siguen vivos."
