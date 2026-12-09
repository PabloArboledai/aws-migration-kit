# Lecciones pagadas el 2026-12-09

Cada lección costó horas. Están aquí para que no vuelvas a pagarlas.

## 1. El 429 de Google es por IP, no por cuenta

fleet-4 (3.130.94.139) 429eaba en AMBAS cuentas Drive desde 01:54 MST.
fleet-3 (3.13.126.231) pasó el probe al intento 1. Cambiar de cuenta no
sirve; cambiar de IP de egreso sí. El uploader debe vivir en el nodo con
la IP limpia, y los demás nodos le mandan staging por rsync VPC.

## 2. Un solo escritor a Drive a la vez

Dos uploaders paralelos a la misma cuenta = tormenta 429 y nadie avanza.
La ventana de escritor único se anota en un archivo (`SINGLE-WRITER-v6.txt`)
y los demás uploaders la respetan con compuerta por pieza. Los escritores
que ya corren NO se matan; el nuevo espera su ventana.

## 3. Archivo por archivo mata el rescate

280.591 archivos pequeños a ~50/min con `transfers=1` = ~93 h. El cuello
es el overhead de API por archivo, no el ancho de banda. Empaca en tars
(3 GiB por pieza, zstd) y sube a MB/s. `/etc` es la excepción: va archivo
por archivo porque tiene cientos de symlinks.

## 4. Piezas grandes fallan en una IP 429eada

Piezas de 6-28 GiB: 0/6. Piezas de 1 GiB con probe antes de cada una:
pasan. Regla: pieza pequeña + probe + backoff + reintento.

## 5. El doble slash rompe el MD5

`rclone md5sum "pg//archivo"` devuelve rc=3 "directory not found" y
MD5 vacío. El script lo interpretaba como "MD5-DIFIERE". Parche:
normalizar el destino con `${d%/}`. Y `rclone md5sum` sin `timeout`
se cuelga minutos: usa `timeout 120` + 3 reintentos.

## 6. El rol de instancia no tiene permisos de S3

`env_auth=true` toma el rol `daniela-fleet-ssm`, sin `s3:ListBucket`:
403 en 6 buckets. La prueba que lo demostró: con
`AWS_PROFILE=daniela-rclone`, `rclone size` devolvió 200 objetos /
11,244 GiB, rc=0. Verifica permisos con `rclone size` ANTES de lanzar
la copia, no después de horas de FAILs.

## 7. El snapshot en AWS no es rescate

Si la cuenta muere, el snapshot muere con ella. El contenido tiene que
estar fuera de AWS y verificado por hash. El snapshot es blindaje
temporal, no destino.

## 8. `vmimport` bloquea el export de snapshots

`iam:GetRole` -> `AccessDenied`: sin un rol `vmimport` verificable no
hay export de snapshot EBS a S3 en formato raw. Hay que resolverlo con
una identidad con permiso IAM antes de contar con esa vía.

## 9. Un dump de 0 bytes nunca es un respaldo

El dumpall de Dec 6 de 0 bytes era un intento fallido. Verifica tamaño
> 0 y que el gzip descomprima (`gzip -t`) antes de darlo por bueno.
Igual para Postgres: el usuario `postgres` no existía en tablero; el
listener :5432 era el propio `proxies-db`, no un tercer cluster.

## 10. Los archivos vivos mienten

- CloudTrail crece en vivo: el check dará diferencias por digests
  nuevos. Es carrera, no pérdida.
- `/etc/mtab` (symlink a /proc/mounts): "corrupted on transfer: sizes
  differ". Pseudo-archivo sin valor; exclúyelo.
- Una DB viva copiada por archivos puede ser inconsistente: el dump es
  la vía portable; la copia de archivos, complemento.
- Los 7 diffs de CiverCapsule eran logs vivos que cambian solos: no es
  pérdida, se cierran con un re-run al final.

## 11. `/tmp` se vacía al reiniciar la VM

El reinicio del runtime ~07:12 MST vació /tmp y mató loops y logs
(incluido el log de S3 v2, cuyo estado final quedó no verificable).
Scripts y logs en rutas durables (`~/workspace/`), con `nohup`/`setsid`.

## 12. HP One saturado no es staging

Load 157-207, swap ~99,9%, RAM libre ~180 MB. No usarlo como
intermediario de datos: los datos van directo del servidor origen a
Drive, o por VPC entre fleets. HP One solo para sus propios packs y
como puente de último recurso.

## 13. No dupliques el trabajo ajeno

Dos copias del mismo bucket a dos rutas, dos juegos de snapshots, dos
agentes subiendo lo mismo: gastan cuota (750 GB/día) y ancho de banda.
Antes de lanzar, verifica qué ya corre y qué ya existe en destino.
La coordinación es un archivo de nota, no un mensaje: `NOTA-*.txt`
en el nodo.

## 14. El borrado es administrativo, no automático

Solo tras doble verificación (hash + tamaño) y con manifiesto
verificado. Uno por uno, nunca todos a la vez. Estado del rescate
2026-12-09: 0 borrados, ningún servidor borrable todavía — y así
estuvo bien.
