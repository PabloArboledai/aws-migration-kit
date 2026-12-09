# Runbook de restauración — de Drive a una cuenta AWS nueva

Objetivo: levantar todo en su lugar, como estaba en origen, desde los
manifiestos y los tars de Drive. Si algo no está en un manifiesto
verificado, no existe para la restauración: reclámalo antes de empezar.

## 0. Permisos mínimos en la cuenta destino

Crea un usuario/rol con (ajusta a tu caso; nunca uses root):

- `ec2:*` (instancias, volúmenes, snapshots, AMIs, EIP, VPC, SG)
- `s3:*` en los buckets destino
- `dynamodb:*`, `rds:*`, `lambda:*`, `ecr:*`, `ecs:*`, `sqs:*`, `sns:*`, `budgets:*`
- `iam:PassRole` solo para los roles que vayas a crear

Y un key pair nuevo (`aws ec2 create-key-pair`). Guarda la `.pem` fuera
del repo, chmod 400. Los secretos de la cuenta origen NO se restauran en
claro: van cifrados con `age` (ver `docs/ARCHITECTURE.md` § Seguridad).

## 1. Red y seguridad (no se migran, se recrean)

EIPs, VPC, SG, IAM y Budget no tienen "copia": se recrean desde los
exports JSON de `Config/`:

```bash
aws ec2 create-vpc --cidr-block 172.31.0.0/16
aws ec2 create-security-group --group-name <nombre> --description <desc> --vpc-id <vpc>
aws ec2 authorize-security-group-ingress --group-id <sg> --protocol tcp --port 22 --cidr <tu-ip>/32
aws ec2 allocate-address --domain vpc   # EIP nueva; la vieja no se hereda
```

DNS (Cloudflare, 65 registros en el rescate real) vive fuera de AWS:
solo se re-apunta cuando los servicios nuevos responden.

## 2. EC2 base

Misma AMI base y mismo tipo que en origen (ejemplo real: AL2023
`ami-0c73c62eb5457f044`, `m7i-flex.large`):

```bash
aws ec2 run-instances --image-id ami-0c73c62eb5457f044 \
  --instance-type m7i-flex.large --key-name <tu-key> \
  --security-group-ids <sg> --subnet-id <subnet> \
  --block-device-mappings '[{"DeviceName":"/dev/xvda","Ebs":{"VolumeSize":200,"VolumeType":"gp3"}}]' \
  --user-data file://user-data.sh
```

O restaura desde AMI propia si la exportaste (`register-image` desde el
snapshot exportado, cuando `vmimport` lo permita).

## 3. Datos del nodo

```bash
# 1. Verifica sha256 de cada pieza ANTES de descomprimir
(cd /tmp/restore && sha256sum -c fleet-1.sha256)
# 2. Descomprime en su lugar (las piezas son un solo stream tar+zstd)
cat home-ec2-user.tar.zst.part-* | zstd -d -c | sudo tar -xf - -C /
# 3. Árboles copiados archivo por archivo: rclone copy de Drive al nodo
rclone copy calamaro_andres:Backups_Cluster_Master/AWS-.../fleet-1/etc/ /etc/ --checksum
# 4. Ajusta permisos y dueños (los tars conservan uid/gid; revísalos)
```

## 4. Servicios gestionados

```bash
# DynamoDB: restaura el scan JSONL (o el export oficial a S3)
aws dynamodb batch-write-item --request-items file://muse-conversations.scan.json
# RDS MySQL: desde el snapshot (create-db-instance --db-snapshot-identifier ...)
#   o desde mysqldump: mysql < daniela-fleet-db.sql
# RDS Postgres: desde pg_dumpall: psql -f tablero-pg_dumpall.sql.gz (descomprime antes)
# Lambda: aws lambda create-function --function-name fleet-hello \
#   --runtime python3.12 --role <rol> --handler index.handler --zip-file fileb://fleet-hello-code.zip
# ECR: docker load -i imagen.tar && docker push <repo-nuevo>:<tag>
# ECS/SQS/SNS/Budget: recrea desde los JSON de Config/
```

## 5. DNS y prueba de humo

1. Re-apunta cada subdominio al nuevo servicio.
2. Por servicio, verifica que responde como respondía en origen
   (panel 200, muse-ctl /health, Postgres :5432, etc.).
3. Solo cuando TODOS los servicios pasan la prueba de humo se da por
   restaurado el recurso. Anótalo en el manifiesto de restauración.

## 6. Qué NO se puede restaurar (huecos conocidos)

- `accounts-db` (RDS Postgres cifrado sin acceso KMS): sin snapshot ni
  dump, no hay restauración. Hay que reconstruirla desde otra fuente o
  aceptar la pérdida.
- EIPs, credenciales y secretos en claro: se recrean, no se migran.
- Créditos AWS ($0 en origen): no transferibles.
