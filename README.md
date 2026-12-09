# aws-migration-kit

**Rescata una cuenta AWS completa antes de que la den de baja — y levántala en otra cuenta.**

Kit open source (MIT) nacido de un rescate real: el 2026-12-09, la cuenta AWS
`933399601356` (us-east-2, 5 servidores EC2, ~1,32 TB en S3) estaba a punto de
eliminarse. Con este kit se salvaron los discos, las bases de datos, S3, la
configuración y las sesiones a Google Drive, con verificación por hash, y se
dejó listo el camino para restaurar todo en una cuenta AWS nueva.

> **Ningún comando se desperdicia.** Cada comando que se usó en ese rescate
> está registrado en [`COMMANDS.md`](COMMANDS.md) con su evidencia y su
> porqué. Los scripts reales de aquella noche están tal cual en
> `scripts/archive/2026-12-09-rescue/`; las versiones generalizadas y
> reutilizables viven en `scripts/`.

## Qué migra

| Recurso | Cómo | Estado en el rescate real |
|---|---|---|
| Discos EC2 completos (EBS) | Snapshots EBS + AMIs + copia de archivos o tars a Drive | 5/5 snapshots, 9 AMIs, 439 GiB usados |
| S3 (todos los buckets) | `rclone copy` a Drive, reanudable | 9 buckets, ~663 GiB medidos + ~605 GB civercode |
| DynamoDB | Export a S3 + scan JSONL + gzip | 2/2 tablas verificadas por MD5 |
| RDS (MySQL / Postgres) | Snapshot RDS + `mysqldump` / `pg_dumpall` | MySQL sí; Postgres `accounts-db` quedó como hueco conocido |
| Postgres en contenedor | `pg_dumpall` por contenedor, sin parar nada | 5 dumps, 9,26 MB, MD5 verificado |
| Lambda, ECR, ECS, SQS, SNS, Budget, IAM, VPC | Export de config JSON + código zip + `docker pull`/`save` | Config sí; imágenes ECR pendientes de pull |
| Sesiones / estado | Export portable + verificación | 11/11 sesiones |

## Uso rápido

```bash
# 1. Inventario (solo lectura, no toca nada)
./scripts/inventory/aws-inventory.sh

# 2. Blindaje dentro de AWS (rápido, no es el rescate: el snapshot solo
#    en AWS NO es rescate, pero compra tiempo)
./scripts/snapshots/create-ebs-snapshots.sh
./scripts/snapshots/create-amis.sh

# 3. Empacar cada disco en tars reanudables (NO archivo por archivo:
#    280.591 archivos pequeños = ~93 h por overhead de API; en tars = horas)
./scripts/pack/pack-disk-tars.sh --node fleet-1 --dest calamaro_andres:Backups_Cluster_Master/AWS

# 4. Subir con reintento automático y probe anti-429
./scripts/upload/rclone-direct.sh --node fleet-1

# 5. Verificar por hash antes de dar nada por salvado
./scripts/verify/verify-drive.sh --node fleet-1

# 6. Solo tras doble verificación: apagar y borrar uno por uno
./scripts/teardown/delete-one-by-one.sh --node fleet-2 --manifest manifests/fleet-2.verified.json

# 7. Restaurar en una cuenta AWS nueva
./scripts/restore/restore-to-new-account.sh --manifest manifests/
```

Lee [`docs/RESTORE.md`](docs/RESTORE.md) antes del paso 7 y
[`docs/LESSONS.md`](docs/LESSONS.md) antes de cualquier otra cosa: ahí están
los errores que ya pagamos (429 por IP, escritor único, doble slash en MD5,
rol de instancia sin permisos, `vmimport` bloqueado).

## Reglas duras del kit

1. **Solo `rclone copy`, nunca `sync`.** Un `sync` borra en destino lo que
   no está en origen; en un rescate eso es perder datos.
2. **Nada se borra sin doble verificación** (hash + tamaño en destino, y
   prueba de restaurabilidad). Borrado uno por uno, nunca todos a la vez.
3. **Nada se sube en claro a un Drive de tercero**: credenciales
   (`.aws/`, `.ssh/*.pem`, `.env`, `*.key`, `rclone.conf`) se excluyen
   siempre; van cifradas aparte con `age`/`sops` o no van.
4. **Un solo escritor a Drive a la vez** por cuenta destino. Dos
   uploaders paralelos = tormenta HTTP 429 de Google y nadie avanza.
5. **Probe de 10 MB antes de cada pieza.** Si el probe falla, se espera,
   no se insiste.
6. **Nunca se para, reinicia ni pivota lo que ya corre.** El método nuevo
   se aplica solo a lo pendiente.
7. **El snapshot en AWS no es rescate.** Si la cuenta muere, el snapshot
   muere con ella. El contenido tiene que estar fuera de AWS y verificado.
8. **Registro vivo obligatorio.** Todo agente que trabaje en una migración
   con este kit DEBE actualizar `PROGRESS.md` y `TODO.md` ANTES de cerrar,
   y registrar su intento en `CHANGELOG.md`. No se repite un intento ya
   registrado sin leer `CHANGELOG.md` primero. Sin actualización del
   registro, el trabajo no está terminado. Ver
   [`docs/MUSE-AGENTS.md`](docs/MUSE-AGENTS.md) — obligatorio para
   agentes de Muse, con la regla dura de que la VM se reemplaza
   constantemente (nada en `/tmp`, scripts en rutas durables).

## Estructura

```
scripts/
  archive/2026-12-09-rescue/   scripts reales del rescate, verbatim
  inventory/                    inventario solo-lectura de la cuenta
  snapshots/                    EBS snapshots + AMIs
  pack/                         tar + zstd en piezas reanudables
  upload/                       rclone directo, v6 escritor único, S3
  databases/                    DynamoDB export, pg_dump, mysqldump
  verify/                       MD5 / rclone check por recurso
  teardown/                     apagado y borrado uno por uno (con guardas)
  restore/                      restauración en cuenta AWS nueva
docs/
  ARCHITECTURE.md               arquitectura del sistema
  PLATFORM.md                   diseño de la plataforma/servicio
  RESTORE.md                    runbook de restauración
  LESSONS.md                    lecciones pagadas el 2026-12-09
  EVIDENCE-2026-12-09.md        números verificados del rescate real
  MUSE-AGENTS.md                instrucciones obligatorias para agentes
                                de Muse (VM reemplazable, registro vivo)
PROGRESS.md                     registro vivo por agente/recurso (%,
                                velocidad, ETA, estado) — actualizar
                                antes de cerrar, regla 8
CHANGELOG.md                    todo lo hecho, cronológico, con qué
                                funcionó, qué falló y ventajas/desventajas
TODO.md                         todo list con checkboxes y responsable
                                (agente ID) por servidor/recurso
config/
  rclone.conf.example           plantilla (sin secretos)
  fleet-areas.tsv               áreas de disco por nodo (ejemplo real)
COMMANDS.md                     registro completo de comandos del rescate
```

## Plataforma / servicio

El objetivo a futuro es que cualquiera que esté a punto de perder su AWS
pueda migrarlo solo: entra sus credenciales AWS + Drive y el sistema migra
su cuenta completa automáticamente. El diseño está en
[`docs/PLATFORM.md`](docs/PLATFORM.md) y la arquitectura en
[`docs/ARCHITECTURE.md`](docs/ARCHITECTURE.md). Gratis / open source, y
usable también como servicio comercial gestionado.

## Licencia

MIT — úsalo, modifícalo, véndelo como servicio, pero no borres los
créditos. Ver [`LICENSE`](LICENSE).
