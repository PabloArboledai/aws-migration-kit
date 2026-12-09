# TODO.md — Todo list del rescate AWS → Calamaro Andrés

> **Última actualización: 2026-12-09 13:49 MST.**
> Estado: `[x]` hecho y verificado · `[~]` en curso · `[ ]` pendiente ·
> `[!]` bloqueado. Responsable = agente ID. Solo se marca `[x]` con
> verificación MD5 / `rclone check` rc=0. Detalle y cifras en
> `PROGRESS.md`; historia y lecciones en `CHANGELOG.md`.

## Discos EC2 (439 GiB) — destino Calamaro

- [~] fleet-1 (59 GiB, 1,5% subido) — directo PID 410460 — resp. `5fdb0a43`
  - [ ] Empacar en tars 2–5 GiB (bajar ETA de ~93 h) — resp. `480aace7` (en curso)
  - [ ] Subir 100% a Calamaro — resp. `5fdb0a43` / `480aace7`
  - [ ] Verificar MD5/check completo — resp. por asignar
  - [ ] Congelar escrituras y re-verificar — resp. por asignar
  - [ ] Apagar y borrar (uno por uno, tras doble verificación) — resp. por asignar
- [ ] fleet-2 (66 GiB, 0%) — caído, vía fleet-4 — resp. `5fdb0a43`
  - [ ] Copiar árbol /opt/migracion/fleet-2 (20 GiB) desde fleet-4 — resp. `5fdb0a43`
  - [ ] Verificar MD5/check completo — resp. por asignar
  - [ ] Apagar y borrar (primero en el orden sugerido) — resp. por asignar
- [~] fleet-3 (44 GiB, 0,3% subido) — directo PID 477107 — resp. `5fdb0a43`
  - [x] pg_dump Postgres (5 dumps, 9,26 MB, MD5 verificado) — resp. `707a1691`
  - [x] pg_dumpall fresco de hoy (8,9 MiB, MD5 verificado) — resp. `5fdb0a43`
  - [ ] Subir resto del disco 100% — resp. `5fdb0a43`
  - [ ] Verificar MD5/check completo — resp. por asignar
  - [ ] Apagar y borrar — resp. por asignar
- [ ] fleet-4 (158 GiB, 0% en Calamaro) — directo PID 834094 en espera — resp. `5fdb0a43`
  - [x] 36,0 GiB en hola_planets (5/10 chunks, MD5 verificado) — resp. `c4db0bda`
  - [ ] Mover chunks verificados hola → Calamaro (Drive→Drive) — resp. por asignar
  - [ ] Subir resto directo a Calamaro — resp. `5fdb0a43`
  - [ ] Verificar MD5/check completo — resp. por asignar
  - [ ] Apagar y borrar (último en el orden sugerido) — resp. por asignar
- [~] fleet-5 (112 GiB, 0,06% subido) — directo PID 25056 — resp. `5fdb0a43`
  - [ ] Subir 100% a Calamaro — resp. `5fdb0a43`
  - [ ] Verificar MD5/check completo — resp. por asignar
  - [ ] Apagar y borrar — resp. por asignar

## S3 (9 buckets, ~1.268 GiB)

- [~] `daniela-free-fleet-backups` (228,21 / 648,75 GiB, 35,2%) — PID 240344 — resp. S3 v2
  - [!] Relanzar antes del timeout 17:02 MST con `--checksum` — resp. por asignar
  - [ ] Verificar MD5/check completo — resp. por asignar
- [~] `ha-backups-daniela` (2,371 / 11,244 GiB, 21,1%) — resp. S3 v2
  - [ ] Subir `discovery-web/.git.tar` (~8,87 GiB) faltante — resp. por asignar
- [~] `daniela-fleet-deploy` (25,9 MiB / 2,954 GiB, 0,9%) — resp. S3 v2
  - [ ] Subir `muse-sessions-20261203.tar` (~3,14 GiB) faltante — resp. por asignar
- [~] `daniela-cloudtrail-logs` (24,0 MiB / 24 MiB, ~99,9%) — resp. S3 v2
  - [ ] Re-verificar 4 logs nuevos faltantes — resp. por asignar
- [x] `daniela-free-fleet-sessions` (161 MiB, 100%, check rc=0) — resp. `9a067fa5`
- [x] `repl-test` + `account-factory-artifacts` ×2 (~2 MiB, 100%, check rc=0) — resp. `9a067fa5`
- [ ] `daniela-civercode-backup` (0 / ~605 GiB, 0%) — HP One PID 362446 — resp. por asignar
  - [ ] Medir y copiar 100% a Calamaro — resp. por asignar
  - [ ] Verificar MD5/check completo — resp. por asignar

## Bases de datos y servicios

- [x] DynamoDB `muse-conversations` (165.961 ítems, MD5) — resp. `17252b17`
- [x] DynamoDB `fleet-comms-bus` (0 ítems, MD5) — resp. `17252b17`
- [x] Postgres fleet-3 (5 dumps + pg_dumpall fresco, MD5) — resp. `707a1691` / `5fdb0a43`
- [x] RDS `daniela-fleet-db` snapshot 20 GiB en AWS — resp. `9a067fa5`
  - [ ] Dump MySQL verificado en Drive — resp. por asignar
- [!] RDS `accounts-db` Postgres — sin snapshot ni dump — resp. por asignar
  - [ ] Resolver `InvalidDBInstanceState` / cifrado y sacar dump — resp. por asignar
- [x] Lambda `fleet-hello` (zip + config en Drive) — resp. `9a067fa5`
- [ ] ECR 11 imágenes (~1,04 GiB) — solo describe/list — resp. por asignar
  - [ ] pull+save de las 11 imágenes a Calamaro — resp. por asignar
- [x] ECS / SQS / SNS / Budget config JSON en Drive — resp. `9a067fa5`
- [x] EBS snapshots 5/5 + AMIs 9/9 en AWS — resp. `17252b17`
  - [!] Export snapshots → Drive bloqueado por `vmimport` (`iam:GetRole` AccessDenied) — resp. por asignar

## Locales

- [~] HP One — resp. `6fc55142` (sin informe final)
  - [x] Packs A–D verificados por sha256 local — resp. rescate locales
  - [~] Pack E en curso (16,5 GiB a las 11:16, gzip vivo) — resp. rescate locales
  - [ ] Subir todo lo que falte y liberar solo lo verificado — resp. `6fc55142`
  - [ ] Verificar Pack E + parches VM — resp. por asignar
- [x] HP CPU — C: 229 MiB → 2,93 GiB — resp. `430b3f30`
  - [x] Perfil / CiverCapsule / ProgramData verificados en Drive (vivos, no borrados)
  - [x] Caché Windows Update borrada (137 MB → 0)
  - [ ] Vigilar C: (sigue crítico 0,6%; ráfaga −3,26 GiB sin causa identificada) — resp. por asignar
- [~] Lenovo — paso 3 DONE 10:34:46; re-run paso 2 en curso — resp. rescate locales
- [~] ASUS — paso 1 verificado; paso 2 Staging ~94% — resp. rescate locales
- [~] ThinkPad — reanudación en curso, sin verificar — resp. rescate locales
- [ ] Esta VM — paquete tar 3,24 GB verificado local, NO subido — resp. por asignar
  - [ ] Subir desde HP One a Drive + `rclone check` — resp. por asignar

## Desbloqueos y decisiones

- [!] Arreglar permiso `rclone-mirror.conf` en fleet-3 (v6 atorado desde 13:34, retiene ventana de fleet-4) — resp. `aa07357d` (lanzado 13:49)
- [ ] Decidir transfers/checkers de fleet-1 (1/2 → 2/4 o más, o aceptar ~93 h) — resp. coordinador
- [ ] Decidir rescate cifrado de credenciales (`.aws/`, `.ssh/*.pem`, `.env`, `*.key`) — nunca en claro — resp. coordinador
- [ ] Unificar kit con repo del coordinador `5020a2e8` — resp. coordinador
- [ ] Publicar kit en GitHub desde host con egress (`./push-to-github.sh`, verificar con `ls-remote`) — resp. por asignar

## Cierre (solo tras doble verificación por recurso)

- [ ] Congelar escrituras por recurso y re-verificar que ya no cambia — resp. por asignar
- [ ] Apagar fleet-2 y fleet-5 (primeros) — resp. por asignar
- [ ] Apagar fleet-1 y fleet-3 — resp. por asignar
- [ ] Borrar S3 en AWS — resp. por asignar
- [ ] Apagar y borrar fleet-4 (último) — resp. por asignar
- [ ] Restauración de prueba en cuenta AWS nueva desde Calamaro — resp. por asignar
- [ ] Añadir resultados finales y primera restauración al repo — resp. por asignar
