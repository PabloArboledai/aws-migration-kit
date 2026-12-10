# PROGRESS.md — Registro vivo del rescate AWS → Calamaro Andrés

> **Última actualización: 2026-12-09 13:49 MST (Ciudad Juárez).**
> Fuente: medición en vivo `~/workspace/.reports/medicion-rescate-calamaro-2026-12-09-1349.md`
> (agente `c69134eb`), rescate directo `rescate-directo-aws-calamaro-2026-12-09.md`
> (agente `5fdb0a43`), desbloqueo v6 `desbloqueo-rescate-v6-2026-12-09.md`
> (agente `707a1691`).
>
> **Regla: este archivo se actualiza ANTES de cerrar cualquier agente de
> migración (ver README, regla 8).** Solo cuentan como salvados los recursos
> con verificación MD5 / `rclone check` rc=0. "Subido" sin verificar NO es
> salvado. Ningún servidor es borrable hasta que su fila diga
> `Verificado: SÍ` y su manifiesto JSON exista.

## Resumen global (13:49 MST)

| Ámbito | Subido / total | % subido | % verificado | Estado |
|---|---|---|---|---|
| Discos EC2 (5 fleets) | ~1,09 GiB / 439 GiB | 0,25% | 0,002% (0,009 GiB) | 0 discos completos |
| S3 (9 buckets) | ~230,8 GiB / ~1.268 GiB | 18,2% | ~0,16 GiB | En curso |
| DynamoDB | 2/2 tablas | 100% | 100% | ✅ Verificado |
| RDS MySQL | snapshot en AWS | — | En AWS, no en Drive | Pendiente export |
| RDS Postgres `accounts-db` | 0 | 0% | NO | 🔴 Hueco mayor |
| EBS snapshots + AMIs | 5/5 + 9/9 | 100% en AWS | En AWS, no en Drive | Blindaje, no rescate |
| **Total Calamaro AWS** | **234,772 GiB, 15.861 objetos** | — | — | Medido 13:41 MST |

**Servidores borrables: 0. Servidores apagados: 0. Nada borrado.**

## Por disco EC2 — destino `calamaro_andres:Backups_Cluster_Master/AWS-933399601356/2026-12-09_03-15-MST/fleet-N/`

| Servidor | Agente | Tarea | Subido / total | % | Verificado | Velocidad | ETA | Estado 13:49 |
|---|---|---|---|---|---|---|---|---|
| fleet-1 `i-0ef07686e3f713b2a` | `5fdb0a43` (directo) / `480aace7` (tars) | Copia directa archivo por archivo + empaque en tars | 903 MiB / 59 GiB | 1,5% | NO | ~50 arch/min, ~1 MiB/min | ~93 h con transfers 1 / checkers 2 | Corriendo PID 410460 desde 12:40:52; /etc casi lista, /home iniciado 13:05; sin ruta mesh en 2 intentos a las 13:40 |
| fleet-2 `i-03428b7b564da2141` | `5fdb0a43` | Vía fleet-4 (caído, no encender) | 0 / 66 GiB | 0% | NO | — | Sin ETA | CAÍDO (Tailscale gris); carpeta no existe en Calamaro; en cola tras áreas fleet-4 |
| fleet-3 `i-0fba14893768e0b18` | `5fdb0a43` (directo) / `707a1691` (v6) | Copia directa + v6 escritor único + pg_dump | 140 MiB / 44 GiB | 0,3% | PARCIAL: solo pg_dump 8,9 MiB SÍ | ~1 MiB/min (/etc) | Restan ~24 GiB; sin ETA fiable, muchas horas | Corriendo PID 477107 desde 12:36; /etc check_rc=1; docker-volumes copiando desde 13:11 |
| fleet-4 `i-02ef936af17f97e57` | `5fdb0a43` (directo) / `c4db0bda` (hola) | Copia directa, en espera de ventana | 0 / 158 GiB | 0% | NO | 0 (esperando) | Sin ETA | Vivo, PID 834094 desde 12:41:10, esperando ventana de escritor único retenida por v6 atorado |
| fleet-5 `i-0ac08f57440028d93` | `5fdb0a43` (directo) | Copia directa | 72 MiB / 112 GiB | 0,06% | NO | ~1 MiB/min (/etc) | Restan ~77 GiB; días a ritmo de archivo chico | Corriendo PID 25056 desde 12:50:41; /etc copiando desde 12:50, sin terminar |

### fleet-4 en hola_planets (segunda copia, no Calamaro)

| Recurso | Agente | Subido / total | Verificado | Estado |
|---|---|---|---|---|
| fleet-4 → `hola_planets:Backups_Cluster_Master/fleet-4/2026-12-09/` | `c4db0bda` | 36,0 GiB / 158,5 GiB (5/10 chunks) | SÍ (MD5 por chunk) | v5 PID 233473 vivo; hijo rclone PID 310478 copiando `/data/discovery-web` (chunk 06) |
| Chunks verificados | — | 05 manifiestos, 09 /home, 08 /opt/fleet-backups, 03 fleet-3, 01 fleet-1 | SÍ | Se pasan Drive→Drive a Calamaro, no se re-suben desde AWS |

## Por bucket S3 — destino Calamaro, medido 13:41 MST

| Bucket | Agente | Subido / total | % | Verificado | Velocidad | ETA | Estado |
|---|---|---|---|---|---|---|---|
| `daniela-free-fleet-backups` (grande) | `9a067fa5` / S3 v2 HP One | 228,21 / 648,75 GiB | 35,2% | NO | ~23 GiB/h pese a 429 | Restan 420,5 GiB → ~18 h; timeout 17:02 MST lo corta en ~3,2 h: relanzar con `--checksum` | PID 240344 vivo 8:38 h; 429 a las 13:35/13:38/13:39 |
| `ha-backups-daniela` | S3 v2 HP One | 2,371 / 11,244 GiB | 21,1% | NO | — | — | 199/200 obj; falta `discovery-web/.git.tar` (~8,87 GiB) |
| `daniela-fleet-deploy` | S3 v2 HP One | 25,9 MiB / 2,954 GiB | 0,9% | NO | — | — | 194/195 obj; falta `muse-sessions-20261203.tar` (~3,14 GiB) |
| `daniela-cloudtrail-logs` | S3 v2 | 24,0 MiB / 24 MiB | ~99,9% | NO | — | — | 5.580/5.584 obj; 4 faltantes son logs nuevos 13:05–13:10 |
| `daniela-free-fleet-sessions` | `9a067fa5` | 161 MiB / 161 MiB | 100% | **SÍ (check rc=0, 13:01)** | — | — | Congelado, 0 cambios en 9,5 h |
| `repl-test` + `account-factory-artifacts` ×2 | `9a067fa5` | ~2 MiB / ~2 MiB | 100% | **SÍ (check rc=0, 13:01)** | — | — | Congelados |
| `daniela-civercode-backup` | HP One PID 362446 | 0 / ~605 GiB | 0% | NO | Sin medir | Sin ETA | Carpeta no existe en Calamaro; HP One sin ruta desde esta VM |
| **Total S3** | — | **~230,8 GiB / ~1.268 GiB** | **18,2%** | **~0,16 GiB** | — | — | Sin civercode: 230,8/663 = 34,8% |

## Bases de datos y servicios

| Recurso | Agente | Subido / total | Verificado | Estado 13:49 |
|---|---|---|---|---|
| DynamoDB `muse-conversations` | `17252b17` | 165.961 ítems, .gz 5.234.482 B | **SÍ (MD5, 03:18)** | En Calamaro `AWS/dynamodb/2026-12-09/` |
| DynamoDB `fleet-comms-bus` | `17252b17` | 0 ítems, .gz 105 B | **SÍ (MD5, 03:18)** | En Calamaro |
| Postgres fleet-3 (5 dumps) | `707a1691` | 9,26 MB / 9,26 MB | **SÍ (MD5)** | `proxies-postgres`, `proxies-proxies_db` (990.699 B, 10 COPY), `tablero-postgres`, `tablero-tablero` (4.581.769 B, 22 COPY), `tablero-tablero_merge_src` (3.688.887 B, 22 COPY); destino `calamaro_andres:Backups_Cluster_Master/AWS/fleet-3/2026-12-09/pg/` |
| Postgres fleet-3 fresco (pg_dumpall hoy) | `5fdb0a43` | 8,9 MiB | **SÍ (copy_rc=0, check_rc=0)** | `tablero-pg_dumpall.sql.gz` 7,9 MiB MD5 `3a564068…`, `proxies-pg_dumpall.sql.gz` 969 KiB MD5 `b5922bbb…` |
| RDS `daniela-fleet-db` (MySQL) | `9a067fa5` | Snapshot 20 GiB en AWS | SÍ en AWS, no en Drive | Snapshot `rescate-2026-12-09-daniela-fleet-db` available; sin dump verificado |
| RDS `accounts-db` (Postgres) | `9a067fa5` | 0 | **NO** | 🔴 Sin snapshot ni dump; 2 intentos `InvalidDBInstanceState`; cifrado inaccesible |
| Lambda `fleet-hello` | `9a067fa5` | zip 305 B + config | **SÍ** | En Calamaro |
| ECR (4 repos, 11 imágenes, ~1,04 GiB) | `9a067fa5` | Solo describe/list (19 archivos) | Parcial | Pull+save pendiente (HP One saturado) |
| ECS / SQS / SNS / Budget | `9a067fa5` | Config JSON (17 archivos) | **SÍ** | En Calamaro |
| EBS snapshots | `17252b17` / `9a067fa5` | 5/5 completed | SÍ en AWS | No en Drive (export bloqueado por `vmimport`, `iam:GetRole` AccessDenied) |
| AMIs | `17252b17` | 9/9 available | SÍ en AWS | No en Drive |

## Uploaders vivos (13:49)

| Uploader | Agente | Velocidad última hora | Estado |
|---|---|---|---|
| v6 PID 467700 (fleet-3) | `707a1691` | **0 GiB/h desde 13:34 — ATORADO**: probe FAIL 13:34 y 13:44, `rclone-mirror.conf: permission denied` | Sin ETA hasta arreglar el permiso; retiene la ventana de escritor único que bloquea a fleet-4 |
| S3 grande PID 240344 (fleet-4) | — | ~23 GiB/h | Vivo; timeout 17:02 MST |
| Directo fleet-1 PID 410460 | `5fdb0a43` | ~50 arch/min | Vivo |
| Directo fleet-3 PID 477107 | `5fdb0a43` | ~1 MiB/min | Vivo |
| Directo fleet-5 PID 25056 | `5fdb0a43` | ~1 MiB/min | Vivo |
| Directo fleet-4 PID 834094 | `5fdb0a43` | 0 (espera ventana) | Vivo, bloqueado por v6 |
| S3 civercode PID 362446 (HP One) | — | Sin medir | Vivo, sin ruta de verificación |
| Backup v5 PID 233473 (fleet-4 → hola) | `c4db0bda` | En curso | Vivo |

## Locales (solo lo verificado)

| Servidor | Agente | Liberado verificado | Estado |
|---|---|---|---|
| HP CPU | `430b3f30` | C: libre 229 MiB (12:20) → 2,93 GiB (~13:05); solo ~137 MB borrados por el agente (caché Windows Update); ~2,6 GiB fue contracción sola del pagefile | Sigue crítico 0,6%; perfil/Capsule/ProgramData verificados en Drive, NO borrados (vivos) |
| HP One | `6fc55142` | **0 GiB liberados verificados**; disco usado 189 → 208 GiB, libre 267 → 247 GiB | Vivo, panel 200, load 231, swap 100%; Pack E comprimiéndose (gzip vivo); agente de liberación sin informe final |
| Lenovo | rescate locales | Paso 3 H:\ 116,148 GiB, 2.982/2.982 arch, DONE 10:34:46; re-run paso 2 en curso | Parcial |
| ASUS | rescate locales | Paso 1 Victor Documents verificado (139 obj / 106.280.232 B); paso 2 Staging ~94% | Parcial |
| ThinkPad | rescate locales | Reanudación 00:58:30, rclone PID 68112 vivo, log escribiendo | En curso, sin verificar |
| Esta VM | rescate locales | Paquete tar 3,24 GB sha256 verificado local, NO subido (egress muerto) | Pendiente de subida desde HP One |

## Discrepancias abiertas (no usar la cifra vieja hasta re-verificar)

- El informe del frente de las 13:00 afirmaba fleet-1 19.975 MiB, fleet-3
  14.524 MiB y fleet-5 57.771 MiB en Calamaro. El `rclone size` en vivo de
  las 13:40 da 903 / 140 / 72 MiB, con MÁS objetos. Método validado por el
  S3 grande (217,8 → 228,2 GiB, tendencia coherente). **Valen las cifras
  de este archivo (13:49), no las de las 13:00.**

## Cómo actualizar este archivo (obligatorio)

1. Medir en vivo (`rclone size` + `rclone check` / MD5), nunca copiar una
   cifra de otro informe sin re-medirla.
2. Actualizar la fecha/hora de la cabecera, la tabla del recurso tocado y
   el resumen global.
3. Si una cifra contradice otra, anotarla en "Discrepancias abiertas" con
   ambas cifras y el método de cada una. No borrar la discrepancia hasta
   re-verificarla.
4. Commit + push con recibo antes de afirmar el avance fuera del repo.

## Actualización 17:30 MST Dec 9 — Llaves + puente (agente 59af9564)
- Llaves: inventario anidado completo en `~/workspace/llaves/` y en `llaves/` de este repo (sin valores en claro); `privado/` en claro solo en esta VM y en `C:\Users\Usuario\Desktop\llaves\privado\` (Lenovo), verificado por tamaño. ThinkPad rclone.conf traído 17:00 MST; HP One rclone.conf pendiente (scp agotó 120 s, archivo existe 8.694 B). Versión cifrada `llaves/cifrado/llaves-privado.tar.gz.age` (46.899 B, age, generada en fleet-1) en esta VM, en Lenovo y en este repo.
- Puente: push por fleet-1 VERIFICADO. `aws-migration-kit` publicado: https://github.com/PabloArboledai/aws-migration-kit — ls-remote HEAD = 6c591ee. `aws-fleet-migration-kit` publicado: https://github.com/PabloArboledai/aws-fleet-migration-kit — ls-remote HEAD = 6bc4afc. Puente replicado (script + gh auth) en fleet-1, fleet-3, fleet-4, fleet-5; fleet-2 caído, pendiente.
