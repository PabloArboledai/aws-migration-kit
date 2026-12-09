#!/bin/bash
# create-amis.sh — AMI por instancia parada (o --no-reboot si está viva).
# Evidencia 2026-12-09: 4 AMIs de instancias paradas 02:51-02:55 MST +
# 5 AMIs `fleet-N-cold-rescue-20261209` 03:16 MST, 9 pendientes en total.
# La AMI de una instancia EN EJECUCIÓN sin --no-reboot la reinicia:
# usa --no-reboot y acepta posible inconsistencia de archivos vivos.
set -u
TAG="${1:-rescate-$(date +%Y%m%d)}"
REGION="${AWS_REGION:-us-east-2}"
AWS=(aws --region "$REGION")
[ -n "${AWS_PROFILE:-}" ] && AWS+=(--profile "$AWS_PROFILE")
for inst in $("${AWS[@]}" ec2 describe-instances --query 'Reservations[].Instances[].InstanceId' --output text); do
  name=$("${AWS[@]}" ec2 describe-instances --instance-ids "$inst" \
    --query 'Reservations[].Instances[].Tags[?Key==`Name`].Value | [0]' --output text)
  state=$("${AWS[@]}" ec2 describe-instances --instance-ids "$inst" \
    --query 'Reservations[].Instances[].State.Name' --output text)
  args=(ec2 create-image --instance-id "$inst" --name "$TAG-$name" --no-reboot)
  [ "$state" != "running" ] && args=(ec2 create-image --instance-id "$inst" --name "$TAG-$name")
  ami=$("${AWS[@]}" "${args[@]}" --query 'ImageId' --output text)
  echo "$inst ($name, $state) -> $ami"
done
