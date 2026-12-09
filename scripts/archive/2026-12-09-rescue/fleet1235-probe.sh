#!/bin/bash
# Probe fleet-1/2/3/5 desde HP One: AWS describe + SSH df/du por nodo.
# Solo lectura. No toca fleet-4. Salida a /tmp/fleet1235/.
export PATH=$HOME/.local/bin:$PATH
OUT=/tmp/fleet1235
mkdir -p $OUT
date -u '+%F %T UTC' > $OUT/started.txt
TZ=America/Ciudad_Juarez date '+%F %T %Z' >> $OUT/started.txt
aws ec2 describe-instances --region us-east-2 \
  --instance-ids i-0ef07686e3f713b2a i-03428b7b564da2141 i-0fba14893768e0b18 i-0ac08f57440028d93 \
  --query 'Reservations[].Instances[].[InstanceId,State.Name,InstanceType,PublicIpAddress,PrivateIpAddress,LaunchTime,BlockDeviceMappings[].Ebs.VolumeId]' \
  --output json > $OUT/describe.json 2> $OUT/describe.err
echo "describe rc=$?" >> $OUT/started.txt
aws ec2 describe-volumes --region us-east-2 \
  --filters Name=attachment.instance-id,Values=i-0ef07686e3f713b2a,i-03428b7b564da2141,i-0fba14893768e0b18,i-0ac08f57440028d93 \
  --query 'Volumes[].[VolumeId,Size,State,Attachments[0].InstanceId,Attachments[0].Device]' \
  --output json > $OUT/volumes.json 2> $OUT/volumes.err
echo "volumes rc=$?" >> $OUT/started.txt
# SSH por IP publica (si describe dio IP) y por Tailscale
python3 - "$OUT/describe.json" <<'PYEOF'
import json,sys
try:
    d=json.load(open(sys.argv[1]))
except Exception as e:
    print("no describe json:",e); sys.exit(0)
for inst in d:
    print(inst[0], inst[1], inst[2], "pub=",inst[3], "priv=",inst[4], "launch=",inst[5])
PYEOF
> $OUT/instances.txt 2>&1
cat $OUT/instances.txt
for spec in "fleet-1 i-0ef07686e3f713b2a" "fleet-2 i-03428b7b564da2141" "fleet-3 i-0fba14893768e0b18" "fleet-5 i-0ac08f57440028d93"; do
  set -- $spec; name=$1
  pub=$(python3 -c "import json;d=json.load(open('$OUT/describe.json'));print([i[3] for i in d if i[0]=='$2'][0] or '')" 2>/dev/null)
  echo "== $name pub=$pub" | tee -a $OUT/ssh.log
  if [ -n "$pub" ]; then
    timeout 60 ssh -i ~/.ssh/daniela-fleet.pem -o StrictHostKeyChecking=no -o ConnectTimeout=15 -o BatchMode=yes ec2-user@$pub \
      'hostname; echo ---; df -h; echo ---; lsblk -o NAME,SIZE,TYPE,MOUNTPOINT; echo ---; du -sh /home/ec2-user 2>/dev/null; ls /home/ec2-user | head -40; echo ---; which rclone; rclone listremotes 2>/dev/null' \
      > $OUT/ssh-$name.txt 2>&1
    echo "$name ssh rc=$? pub=$pub" | tee -a $OUT/ssh.log
  else
    echo "$name sin IP publica en describe" | tee -a $OUT/ssh.log
  fi
done
date -u '+%F %T UTC terminado' >> $OUT/started.txt
echo DONE
