#!/bin/bash
# Snapshots EBS + AMI de fleet-1..5 — 2026-12-09, cuenta Daniela 933399601356, us-east-2
# Solo API AWS, nada de cómputo local pesado. Salida: /tmp/snap-ebs-20261209.out (stdout redirigido)
# No arranca ni para ninguna instancia. No borra nada.
P=daniela-rclone
export AWS_PAGER=""
TS=$(TZ=America/Ciudad_Juarez date '+%F %T %Z')
echo "INICIO SNAPSHOTS EBS $TS perfil=$P"
echo "== describe-volumes =="
timeout 300 aws --profile "$P" --no-cli-pager ec2 describe-volumes --output json 2>&1 | grep -E '"VolumeId"|"Size"|"State"|"SnapshotId"|"InstanceId"' | head -60
echo "rc=$?"
echo "== describe-snapshots self (existentes) =="
timeout 300 aws --profile "$P" --no-cli-pager ec2 describe-snapshots --owner-ids self --output json 2>&1 | grep -cE '"SnapshotId"'
echo "== describe-images self (existentes) =="
timeout 300 aws --profile "$P" --no-cli-pager ec2 describe-images --owners self --output json 2>&1 | grep -cE '"ImageId"'

snap() {
  local vol="$1" name="$2"
  echo "== snapshot $name $vol inicio $(TZ=America/Ciudad_Juarez date '+%F %T %Z') =="
  local id
  id=$(timeout 300 aws --profile "$P" --no-cli-pager ec2 create-snapshot --volume-id "$vol" \
    --description "snap-20261209-$name pre-baja cuenta Daniela" \
    --tag-specifications "ResourceType=snapshot,Tags=[{Key=Name,Value=$name-snap-20261209},{Key=Project,Value=Idea Incubator},{Key=Fecha,Value=2026-12-09}]" \
    --query SnapshotId --output text 2>&1)
  echo "snapshot $name $vol => $id"
  echo "$name $vol $id" >> /tmp/snap-ebs-20261209.ids
}

ami() {
  local inst="$1" name="$2"
  echo "== ami $name $inst inicio $(TZ=America/Ciudad_Juarez date '+%F %T %Z') =="
  local id
  id=$(timeout 300 aws --profile "$P" --no-cli-pager ec2 create-image --instance-id "$inst" --no-reboot \
    --name "$name-ami-20261209" --description "ami-20261209-$name pre-baja cuenta Daniela" \
    --tag-specifications "ResourceType=image,Tags=[{Key=Name,Value=$name-ami-20261209},{Key=Project,Value=Idea Incubator}]" \
    --query ImageId --output text 2>&1)
  echo "ami $name $inst => $id"
  echo "AMI $name $inst $id" >> /tmp/snap-ebs-20261209.ids
}

rm -f /tmp/snap-ebs-20261209.ids
snap vol-0d1547ffcf58c0edb fleet-1
snap vol-02dc97373770f4520 fleet-2
snap vol-0ef048a2472e0e6e8 fleet-3
snap vol-0467e1ebef05ce55f fleet-4
snap vol-0249f44f0703ab0df fleet-5
ami i-0ef07686e3f713b2a fleet-1
ami i-03428b7b564da2141 fleet-2
ami i-0fba14893768e0b18 fleet-3
ami i-0ac08f57440028d93 fleet-5
echo "== ids creados =="
cat /tmp/snap-ebs-20261209.ids 2>/dev/null
echo "== poll snapshots hasta completed (max 40 x 60s) =="
for i in $(seq 1 40); do
  echo "poll $i $(TZ=America/Ciudad_Juarez date '+%F %T %Z')"
  timeout 240 aws --profile "$P" --no-cli-pager ec2 describe-snapshots --owner-ids self \
    --query 'Snapshots[?contains(Description, `snap-20261209`)].{Id:SnapshotId,Vol:VolumeId,State:State,Size:VolumeSize,Desc:Description}' --output table 2>&1
  echo "rc=$?"
  sleep 60
done
echo "== poll AMIs =="
timeout 240 aws --profile "$P" --no-cli-pager ec2 describe-images --owners self \
  --query 'Images[?contains(Name, `ami-20261209`)].{Id:ImageId,Name:Name,State:State}' --output table 2>&1
echo "FIN SNAPSHOTS EBS $(TZ=America/Ciudad_Juarez date '+%F %T %Z')"
echo "== rclone remotes HP One (para S3->Calamaro) =="
timeout 180 sudo -n rclone --config /home/miguel/.config/rclone/rclone.conf listremotes 2>&1
echo "rc=$?"
