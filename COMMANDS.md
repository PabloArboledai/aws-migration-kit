# Registro de comandos — rescate AWS 2026-12-09
# Ningún comando se desperdicia: todo lo que se usó, con su evidencia y su porqué.
# Origen: informes en ~/workspace/.reports/ (inventario-salvar, calamaro-rescate-frio,
# snapshots-ebs-calamaro, desbloqueo-rescate-v6, rescate-directo-aws-calamaro,
# salvar-todo-2026-12-09-final). Horas MST (America/Ciudad_Juarez, UTC-7).
# Los scripts están en scripts/archive/2026-12-09-rescue/ (verbatim) y las
# versiones generalizadas en scripts/.

## 0. Contexto (cuenta origen)

```bash
aws sts get-caller-identity
# -> cuenta 933399601356, usuario daniela-automation, us-east-2
aws freetier get-account-plan-state
# -> PAID, ACTIVE, $0.00 (la tarjeta añadida ~00:15 MST actualizó Free -> PAID)
```

## 1. Inventario (solo lectura)

```bash
aws ec2 describe-instances / describe-volumes / describe-snapshots --owner-ids self
aws ec2 describe-images --owners self
aws s3api list-buckets
aws dynamodb list-tables
aws rds describe-db-instances
aws lambda list-functions
aws ecr describe-repositories
rclone size :s3,provider=AWS,env_auth=true,region=us-east-2:<bucket>/
rclone about calamaro_andres:   # 5 TiB total, 992 GiB usado, 4.031 TiB libres (01:40 MST)
rclone about hola_planets:      # 5 TiB total, 3.325 TiB usado, 648.888 GiB libres
```
Por qué: sin inventario no se sabe qué hay que salvar. Resultado: 5× m7i-flex.large,
800 GiB EBS, 9 buckets S3 ~663 GiB medidos, DynamoDB 165.961 ítems, 2 RDS, 1 Lambda,
4 repos ECR / 11 imágenes. (Ver `docs/EVIDENCE-2026-12-09.md`.)

## 2. Snapshots EBS + AMIs (blindaje dentro de AWS)

```bash
# Un snapshot por volumen (script: scripts/archive/2026-12-09-rescue/snap-ebs-20261209.sh)
aws ec2 create-snapshot --volume-id vol-0d1547ffcf58c0edb \
  --description "rescate-frio-2026-12-09-calamaro fleet-1"
# fleet-1 snap-02a655f01bdf7f0c2 02:36 | fleet-2 snap-08c98880b4d35a92b 02:38
# fleet-3 snap-011ac24f649ff005b 02:42 | fleet-4 snap-002d9caf8d944c497 02:46
# fleet-5 snap-0b907f8d00adda6a7 02:49
aws ec2 wait snapshot-completed --snapshot-ids snap-...
# Segundo juego 03:04 (otro agente) + 5 AMIs fleet-N-cold-rescue-20261209 03:16
aws ec2 create-image --instance-id i-0ef07686e3f713b2a --name fleet-1-cold-rescue-20261209
# fleet-4 en vivo: create-image --no-reboot (sin reinicio)
```
Por qué: el snapshot es rápido y compra tiempo. Por qué NO basta: el snapshot
vive dentro de la cuenta origen; si la cuenta muere, muere con ella.

## 3. Export de snapshot a Drive (BLOQUEADO — documentado para que no se repita)

```bash
aws iam get-role --role-name vmimport
# -> AccessDenied (06:05 MST). No es NoSuchEntity: falta permiso IAM.
# Sin vmimport no hay export-snapshot a S3 en formato raw.
```
Pendiente: una identidad con permiso IAM para verificar/crear `vmimport` y
lanzar el export de los 5 snapshots al bucket, luego a Drive.

## 4. Copia de disco a Drive — archivo por archivo (v1-v5, fleet-4 -> hola_planets)

```bash
rclone copy /opt/migracion/fleet-1 calamaro_andres:... --checksum --retries 10 --bwlimit 20M
rclone check /origen destino --one-way   # MD5 por archivo
rclone md5sum remote:ruta/archivo        # MD5 de un archivo en Drive
```
Resultado: 5/10 chunks, 36,0 GiB verificados con MD5 en hola_planets
(01, 03, 05, 08, 09). Faltan 02, 04, 06, 07, 10 ≈ 122 GiB.
Lección: a las 01:54 MST empezó la tormenta HTTP 429 de Google; v4 murió,
v5 siguió. Piezas de 6-28 GiB eran demasiado grandes para una IP 429eada.

## 5. Copia Drive -> Drive (hola_planets -> Calamaro, sin re-leer el disco)

```bash
# calamaro-copy-v2.sh: cooldown 30 min, probe 10 MB antes de cada chunk,
# bwlimit 15M, pausa 300 s entre chunks.
rclone copy hola_planets:Backups_Cluster_Master/fleet-4/2026-12-09/ \
  calamaro_andres:Backups_Cluster_Master/AWS/fleet-4/2026-12-09/ --checksum
```
Resultado: chunk 05 (51.200 B) OK con MD5 `d93c4600...` 02:35 MST; chunk 08
FAIL 429 02:44. Lección: copiar Drive->Drive evita re-leer el disco y
re-subir bytes, pero sufre el mismo 429.

## 6. S3 -> Drive (el 403 y su causa raíz)

```bash
# FALLÓ con rol de instancia (env_auth=true -> daniela-fleet-ssm):
rclone copy :s3,provider=AWS,env_auth=true,region=us-east-2:ha-backups-daniela/ \
  calamaro_andres:... --checksum
# -> 403 en 6 buckets: el rol NO tiene s3:ListBucket (ni ec2:DescribeSnapshots).
# PRUEBA del arreglo (03:18 MST):
AWS_PROFILE=daniela-rclone rclone size :s3,provider=AWS,env_auth=true,region=us-east-2:ha-backups-daniela/
# -> Total objects: 200, Total size: 11.244 GiB, rc=0
```
Resultado: 4 buckets chicos verificados (sessions, repl-test, artifacts ×2);
3 parciales (cloudtrail 41 digests nuevos, deploy falta 1 tar, ha-backups
falta 1 tar); grande 648,8 GiB en curso (PID 240344, ~12 h a 15 MB/s);
civercode-backup ~605 GB en curso desde HP One.
Lección: dos copias del mismo bucket a dos rutas duplican cuota y ancho
de banda; consolida en una sola ruta canónica.

## 7. DynamoDB -> Drive (VERIFICADO 2/2)

```bash
aws dynamodb scan --table-name muse-conversations --output json > muse-conversations.scan.json
gzip muse-conversations.scan.json
rclone copy muse-conversations.scan.json.gz calamaro_andres:Backups_Cluster_Master/AWS/dynamodb/2026-12-09/ --checksum
rclone md5sum calamaro_andres:.../muse-conversations.scan.json.gz
# muse-conversations: 165.961 ítems, scan 154.498.873 B, .gz 5.234.482 B,
# MD5 8a5ee075037463b37c08f24450038503 local = Drive ✓
# fleet-comms-bus: 0 ítems, .gz 105 B, MD5 1f6dfeedfa76ac2fa77711eb57684c79 ✓
# Además: export oficial a S3 COMPLETED 04:27 (9 obj, 3,7 MiB).
```

## 8. RDS

```bash
aws rds create-db-snapshot --db-instance-identifier daniela-fleet-db \
  --db-snapshot-identifier rescate-2026-12-09-daniela-fleet-db
# -> available 03:45:23 MST, 20 GiB ✓
aws rds create-db-snapshot --db-instance-identifier accounts-db ...
# -> InvalidDBInstanceState, 2 intentos 03:49/03:50. Sin snapshot ni dump.
# accounts-db: Postgres 16.13, inaccessible-encryption-credentials-recoverable.
# Sin acceso público, sin contraseña master localizada: HUECO MAYOR.
```

## 9. Postgres en contenedor (pg_dump, sin parar nada)

```bash
docker exec fleet-tablero_db pg_dumpall -U <superusuario> | gzip > tablero-pg_dumpall.sql.gz
docker exec proxies-db pg_dumpall -U <superusuario> | gzip > proxies-pg_dumpall.sql.gz
# tablero 7,9 MiB MD5 3a564068d48eb1f3a62e13464aa68601 ✓
# proxies 969 KiB MD5 b5922bbbab50ab985bc76a0fb53e67de ✓
# + 3 dumps más (proxies-postgres, tablero-postgres, tablero_merge_src): 9,26 MB total, MD5 ✓
```
Lecciones: el usuario `postgres` no existía en tablero (rol inexistente);
el listener :5432 era el propio `proxies-db` publicado, no un tercer
cluster Patroni; un dump de 0 bytes nunca es un respaldo.

## 10. Lambda / ECR / config

```bash
aws lambda get-function --function-name fleet-hello > fleet-hello.json
# código zip 305 B + config en Drive ✓
aws ecr describe-repositories; aws ecr list-images --repository-name <repo>
# 4 repos, 11 imágenes ~1,04 GiB: describe/list sí, docker pull+save NO (HP One saturado)
aws ecs list-clusters; aws sqs list-queues; aws sns list-topics
aws budgets describe-budgets --account-id 933399601356
```

## 11. El desbloqueo: v6, escritor único, piezas de 1 GiB

```bash
# Por qué fleet-3 y no fleet-4: el 429 es POR IP (fleet-4 3.130.94.139 429ea
# en ambas cuentas Drive; fleet-3 3.13.126.231 pasó el probe al intento 1).
# Nota de coordinación: fleet-4:/home/ec2-user/fleet4-backup-work/SINGLE-WRITER-v6.txt
# Script: scripts/archive/2026-12-09-rescue/rescate-v6-calamaro-2026-12-09.sh
# Reglas: piezas 1 GiB, probe 10 MB antes de cada pieza (máx 6 intentos,
# backoff 600 s), bwlimit 8M, transfers 1, pausa 120 s, MD5 por archivo +
# rclone check por lote, staging fleet-4 -> fleet-3 por rsync VPC.
# Bugs corregidos en vivo:
#  1. rclone md5sum sin timeout se colgaba -> timeout 120 + 3 reintentos.
#  2. Doble slash "pg//archivo" -> rclone md5sum rc=3 "directory not found".
#     Parche: normalizar destino ${d%/}.
```

## 12. El empaque: tars (mata las 93 h)

```bash
# fleet-1: 280.591 archivos, 32,2 GiB, ~50 arch/min con transfers=1 -> ~93 h.
# Causa: overhead de API por archivo pequeño, no el ancho de banda.
sudo tar --exclude='*.pem' ... -cf - -C / home/ec2-user \
  | zstd -3 -T2 | split -b 3G -d - "$WORK/home-ec2-user.tar.zst.part-"
(cd "$WORK" && sha256sum home-ec2-user.tar.zst.part-* > home-ec2-user.sha256)
rclone copy "$WORK" "$DEST" --include "home-ec2-user.tar.zst.part-*" \
  --checksum --transfers 4 --checkers 8 --retries 10 --timeout 300s
rclone check "$WORK" "$DEST" --one-way --include "home-ec2-user.tar.zst.part-*"
# Script: scripts/archive/2026-12-09-rescue/tar-fleet-1.sh
```

## 13. Rescate directo desde cada servidor (sin locales, sin HP One)

```bash
# Script: scripts/archive/2026-12-09-rescue/directo-calamaro.sh
# Destino: calamaro_andres:Backups_Cluster_Master/AWS-933399601356/2026-12-09_03-15-MST/fleet-N/
# fleet-1 PID 410460 (12:40), fleet-3 PID 477107 (12:36, pg_dump verificado),
# fleet-4 PID 834094 (12:41, en espera de ventana), fleet-5 PID 25056 (12:50).
# Config rclone copiada por scp desde fleet-4 (9.252 B), temporal destruida con shred.
# /etc como ec2-user falla en archivos root-only: relanzar con sudo.
# /etc/mtab (symlink a /proc/mounts): "corrupted on transfer: sizes differ" — pseudo-archivo, sin valor.
```

## 14. Verificación (la única que cuenta)

```bash
rclone check "$LOCAL" "$REMOTE" --one-way   # rc=0 = MD5 OK
# Triple evidencia de entrega: copy rc=0 + check rc=0 + tamaño Drive = tamaño local.
# Un 202/accepted/message_id solo es aceptación, nunca entrega.
```

## 15. Borrado (uno por uno, solo tras doble verificación)

```bash
aws ec2 stop-instances --instance-ids i-...
aws ec2 wait instance-stopped --instance-ids i-...
aws ec2 terminate-instances --instance-ids i-...
# Orden sugerido: fleet-2 y fleet-5 primero, luego fleet-1/3, luego S3, fleet-4 al final.
# Estado 2026-12-09: 0 borrados. Ningún servidor era borrable todavía.
```

## 16. Créditos Explore AWS ($20 no ganado — registrado para no repetirlo)

```bash
# Bedrock Nova Micro por CLI desde HP One (00:59 MST):
aws bedrock-runtime invoke-model --model-id us.amazon.nova-micro-v1:0 \
  --body '{"messages":[{"role":"user","content":[{"text":"Hola"}]}]}' out.json
# -> OK, 17 tokens, 400 ms. El crédito NO se publicó: la cuenta ya era PAID
# (tarjeta añadida ~00:15 MST) y el saldo era $0,00 -> $0,00.
# La actividad pendiente era Bedrock "Utilice un modelo fundacional".
```
