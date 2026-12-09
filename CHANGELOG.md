# CHANGELOG.md — Todo lo hecho en el rescate AWS 2026-12-09 (y qué se aprendió)

> Orden cronológico, horas MST Ciudad Juárez. Cada entrada lleva agente,
> qué se intentó, qué funcionó, qué falló y la lección. **Antes de
> reintentar algo, lee aquí: si ya se intentó y falló por una causa
> conocida, no se repite sin cambiar el método.**
>
> Fuentes: informes en `~/workspace/.reports/` y `docs/EVIDENCE-2026-12-09.md`.
> Las cifras verificadas en vivo están en `PROGRESS.md` (13:49 MST).

## 00:15–01:15 — Créditos Explore AWS ($20 que no se ganó)

- **Agente:** `d83ecfe7` (coordinador créditos).
- **Qué se intentó:** completar la actividad pendiente de Explore AWS
  ("Utilice un modelo fundacional", Bedrock) para ganar $20 y llegar a $200.
- **Qué funcionó:** invocación Bedrock por CLI desde HP One, Nova Micro,
  00:59 MST, OK 17 tokens, 400 ms.
- **Qué falló:** el crédito nunca se publicó. Balance freetier $0,00 → $0,00.
  La cuenta ya era PAID (la tarjeta añadida ~00:15 la actualizó de Free a
  PAID) y los créditos estaban en $0.
- **Ventaja del método:** CLI desde HP One, sin navegador, verificable.
- **Desventaja:** la consola es la única que resuelve el saldo real; el
  widget "No iniciada" no se mueve por CLI.
- **Lección:** con plan PAID el tiempo ya no lo limita el crédito, lo
  limita la cuenta misma. No prometer $20 sin verificar Billing → Credits.

## 00:25–04:56 — fleet-4 a hola_planets (36 GiB verificados)

- **Agente:** `c4db0bda` (coordinador fleet-4).
- **Qué se intentó:** disco completo de fleet-4 (200 GiB, 160 GiB usados)
  a `hola_planets:Backups_Cluster_Master/fleet-4/2026-12-09/`, en 10 chunks
  por carpeta, con `rclone copy --checksum`.
- **Qué funcionó:** 5/10 chunks, 36,0 GiB, MD5 verificado (manifiestos,
  /home, /opt/fleet-backups, fleet-3, fleet-1). Antes de esto, 0 B de
  fleet-4 en Drive (verificado 01:09–01:20).
- **Qué falló:** HTTP 429 de Google desde 01:54 MST; 10/10 intentos
  `rclone copy` fallidos 03:17–03:42. v4 lanzada 02:21, v5 lanzada 04:54
  (PID 233473, sigue viva).
- **Ventaja:** chunks por carpeta, reanudables, MD5 por chunk; nada se
  paró ni se borró.
- **Desventaja:** destino `hola_planets` y no Calamaro (la orden de
  Calamaro llegó a las 01:28, cuando la copia ya había empezado). Piezas
  de 6–28 GiB demasiado grandes para una IP 429eada.
- **Lección:** el destino se fija ANTES de subir el primer byte. Las
  piezas grandes se parten; lo ya subido se mueve Drive→Drive, no se
  re-sube.

## 01:28–06:12 — Rescate a Calamaro (snapshots, DynamoDB, S3 chicos)

- **Agente:** `9a067fa5` (coordinador Calamaro).
- **Qué se intentó:** todo lo portable a
  `calamaro_andres:Backups_Cluster_Master/AWS-933399601356/2026-12-09_03-15-MST/`,
  borrar uno por uno solo tras doble verificación.
- **Qué funcionó:** EBS snapshots en frío 5/5 completed; AMIs; DynamoDB
  2/2 verificado 03:18 (165.961 ítems, MD5); RDS MySQL snapshot 20 GiB
  available; Lambda zip + config; S3 4 buckets chicos verificados
  (check rc=0); config ECS/SQS/SNS/Budget.
- **Qué falló:** export de snapshots EBS → Drive NO lanzado (rol
  `vmimport` no verificable, `iam:GetRole` AccessDenied); RDS
  `accounts-db` sin snapshot ni dump (2 intentos, `InvalidDBInstanceState`);
  S3 `civercode-backup` sin medir ni copiar; ECR solo describe/list.
- **Causa raíz encontrada:** el 403 de S3 era el rol de instancia
  `daniela-fleet-ssm` (sin `s3:ListBucket` ni `ec2:DescribeSnapshots`);
  con `AWS_PROFILE=daniela-rclone` el `rclone size` funciona (rc=0).
- **Lección:** el rol que corre el comando importa tanto como el comando.
  Verificar permisos con un `size` barato antes de lanzar la copia grande.

## 02:36–03:21 — Snapshots EBS + AMIs (blindaje en AWS)

- **Agente:** `17252b17` (coordinador snapshots; el primer intento
  `48ffc7ac` murió por timeout de base de datos, sin trabajo hecho).
- **Qué funcionó:** 2 juegos de snapshots, 5/5 completed; 9 AMIs
  available (4 `fleet-N-ami-20261209` + 5 `fleet-N-cold-rescue-20261209`).
- **Qué falló:** nada en esta pasada; el segundo juego quedó 0% un rato
  y luego completó.
- **Ventaja:** snapshots en frío sin encender los parados, rápidos.
- **Desventaja / trampa:** el snapshot vive DENTRO de la cuenta origen.
  Si la cuenta muere, el snapshot muere con ella. **Snapshot ≠ rescate.**
- **Lección:** el snapshot compra tiempo, no salva nada. El contenido
  tiene que salir de AWS y verificarse fuera.

## 03:00–07:03 — Rescate en frío (discos 0/5, 429)

- **Agente:** `357da480` (coordinador rescate en frío).
- **Qué se intentó:** volúmenes montados solo-lectura en fleet-4, copia
  completa en frío sin encender fleet-1/2/3/5.
- **Qué funcionó:** lo crítico pequeño verificado en Drive; staging listo;
  fleet-4 recuperó 9/11 contenedores vivos a las 12:20.
- **Qué falló:** 5 discos completos (~439 GB) 0/5 en Drive. Tormenta 429
  desde ~03:02. fleet-1/2/3/5 se encendieron 02:46–02:54 por error del
  brief inicial y se apagaron 03:03:54 tras la corrección en frío.
- **Lección:** un brief mal escrito enciende servidores. La corrección
  en frío se escribe en el brief, no se improvisa en vivo.

## 05:25–11:39 — Rescate urgente (v3, S3 por otros)

- **Agente:** `0fb68d4c` (coordinador rescate urgente).
- **Qué funcionó:** snapshots/AMIs re-verificados; calamaro-copy-v3
  lanzada 05:29:56 (PID 263624, fleet-4) con probe 10 MB OK al intento 1
  (el 429 se había despejado); S3 dejado a HP One v2 y fleet-4 v1, sin
  lanzar un tercer copiador.
- **Qué falló:** v3 terminó 10:23 con 0/6 piezas por 429; fleet-3
  encendida 04:02:38 por OTRO agente (no por este), Postgres vivo, sin
  pg_dump ni rclone corriendo; S3 v1 terminó 11:30 con 9/9 buckets FAIL.
- **Lección:** no duplicar uploaders. Dos copias del mismo bucket a la
  vez duplican carga y 429, no velocidad.

## 12:12–12:36 — Desbloqueo v6 desde fleet-3 (Postgres verificado)

- **Agente:** `707a1691`.
- **Qué se intentó:** un solo escritor a Drive, desde una IP limpia.
- **Qué funcionó:** ventana de escritor único anotada en fleet-4
  (`SINGLE-WRITER-v6.txt`); cambio de IP: fleet-4 (3.130.94.139) 429eada
  desde 01:54 en ambas cuentas Drive → es por IP, no por cuenta;
  fleet-3 (3.13.126.231, load 0,35) probe OK al intento 1; v6 lanzado
  12:31:13, PID 467700, piezas 1 GiB, probe antes de cada pieza,
  bwlimit 8M, MD5 por archivo. **Postgres fleet-3: 5 dumps, 9,26 MB,
  MD5 verificado en Calamaro.** S3 grande +9 GiB en 22 min pese a 429.
- **Bugs corregidos en vivo:** `md5sum` sin timeout se colgaba → timeout
  120 + reintentos; **doble slash `pg//archivo` hace fallar
  `rclone md5sum` ("directory not found", rc=3)** → normalizar destino.
- **Ventaja:** una sola IP limpia + piezas de 1 GiB + probe = avance real.
- **Desventaja:** v6 retiene la ventana de escritor único; si v6 se
  atora, fleet-4 queda bloqueado esperando (eso pasó a las 13:34, ver abajo).
- **Lección:** el 429 es por IP de egreso. Cambiar de IP es más eficaz
  que reintentar desde la misma IP 429eada.

## 12:27–13:16 — Locales: HP One y HP CPU

- **Agentes:** `6fc55142` (HP One, sin informe final) y `430b3f30` (HP CPU).
- **HP One:** vivo, panel 200, sin reinicio, uptime 2 días 23 h
  (verificado por bastión Lenovo, agente `d2a9df15`). Disco usado
  189 → 208 GiB, libre 267 → 247 GiB. Load 231, swap 100%. S3 v2
  PID 87539 murió; su log se perdió con el vaciado de `/tmp` a las
  07:12, así que ha-backups/deploy no se dan por salvados sin
  re-verificar en Calamaro. **0 GiB liberados verificados.**
- **HP CPU:** C: libre 229 MiB → 2,93 GiB. Solo ~137 MB borrados por el
  agente (caché Windows Update); ~2,6 GiB fue contracción sola del
  pagefile (20 → 8 GiB). Perfil, CiverCapsule y ProgramData verificados
  en Drive, NO borrados (vivos). Sigue crítico 0,6%.
- **Lenovo:** paso 3 H:\ 116,148 GiB DONE 10:34:46; re-run paso 2 en curso.
- **ASUS:** paso 1 verificado; paso 2 Staging ~94%.
- **ThinkPad:** reanudación 00:58:30, rclone PID 68112 vivo.
- **Esta VM:** paquete tar 3,24 GB sha256 verificado local, NO subido
  (egress muerto).
- **Lección:** `/tmp` se vacía al reiniciar la VM (07:12). Logs y scripts
  van en rutas durables (`~/workspace/`), nunca en `/tmp`.

## 12:36–13:02 — Rescate directo desde cada fleet

- **Agente:** `5fdb0a43` (4 subagentes, uno por fleet).
- **Qué se intentó:** cada fleet sube su disco DIRECTO a Calamaro, sin
  locales, sin HP One, sin fleet-4 como intermediario de datos.
- **Qué funcionó:** probes 10 MB OK al primer intento en los 4 fleets
  (el 429 se levantó al mediodía); fleet-3 pg_dumpall fresco de hoy
  verificado (8,9 MiB, MD5); fleet-4 en espera de ventana; fleet-1/3/5
  corriendo.
- **Qué falló / pendiente:** fleet-1 a ~93 h con transfers 1 / checkers 2
  (ver método siguiente); fleet-4 bloqueado por la ventana de v6;
  credenciales excluidas en fleet-4 (`.aws/`, `.ssh/*.pem`, `.env`,
  `*.key`) — no se suben en claro a Drive de tercero; falta decidir su
  rescate cifrado aparte.
- **Lección:** directo desde el origen es lo correcto. El intermediario
  solo añade un salto que se satura.

## 13:31–13:49 — Medición en vivo y el cuello de los archivos pequeños

- **Agente:** `c69134eb` (medición).
- **Hallazgo:** discos en Calamaro **1,09 GiB / 439 GiB (0,25%)**,
  verificado 0,009 GiB; S3 **230,8 GiB / 1.268 GiB (18,2%)**.
  Discrepancia: el frente de las 13:00 afirmaba 19,9 / 14,5 / 57,8 GiB
  en fleet-1/3/5; el `rclone size` en vivo da 903 / 140 / 72 MiB.
  **Valen las cifras medidas en vivo, no las afirmadas.**
- **Método archivo por archivo vs tars — ventajas y desventajas:**
  - *Archivo por archivo:* ventaja, reanudable por archivo y verificable
    por archivo; desventaja, cada archivo chico cuesta una llamada a la
    API de Drive + check + MD5. fleet-1: 280.591 archivos a ~50/min =
    **~93 h**. El cuello es overhead de API, no ancho de banda.
  - *Tars (tar + zstd, piezas 2–5 GiB):* ventaja, un solo stream por
    pieza, MB/s reales, sin 280.591 llamadas; desventaja, hay que
    empaquetar primero (CPU/disco local) y una pieza corrupta cuesta
    re-subir 2–5 GiB, no un archivo. **Es el método elegido a partir de
    las 13:33 (agente `480aace7`).**
- **Método un solo escritor vs paralelo:**
  - *Un solo escritor:* ventaja, no hay tormenta 429; desventaja, si el
    escritor se atora, todos esperan (v6 atorado desde 13:34 por
    `permission denied` en `rclone-mirror.conf`, fleet-4 esperando).
  - *Paralelo sin coordinar:* ventaja aparente, más bocas; desventaja
    real, 429 para todos y nadie avanza (lo visto 01:54–05:00).
  - **Regla vigente:** un escritor por cuenta destino, con ventana
    explícita y con dueño que la libere si se atora.
- **Método hola_planets vs Calamaro:**
  - *hola_planets:* ventaja, ya tenía la convención `Backups_Cluster_Master`
    y espacio libre; desventaja, no era el destino ordenado, y lo subido
    ahí hay que moverlo Drive→Drive.
  - *Calamaro:* ventaja, destino ordenado por Rubén, 4,031 TiB libres;
    desventaja, empezó vacío de AWS y hubo que construir la estructura.
  - **Regla vigente:** todo nuevo va a Calamaro; lo verificado en hola se
    mueve Drive→Drive, no se re-sube.
- **Método directo vs vía fleet-4 / HP One:**
  - *Directo:* ventaja, un salto menos, sin saturar locales; desventaja,
    cada fleet necesita su config rclone.
  - *Vía fleet-4 / HP One:* ventaja, un solo punto de control;
    desventaja, ese punto se satura (HP One load ~200, swap 100%) y se
    vuelve el cuello de todo.
  - **Regla vigente:** directo desde el origen, salvo fleet-2 (caído).

## 13:36–13:46 — Kit de migración en GitHub (local, no publicado)

- **Agentes:** `6c12f87c` (kit + plataforma) y `5020a2e8` (migración
  completa empacada, en curso).
- **Qué funcionó:** repo local `~/workspace/aws-migration-kit`, commit
  `576c53b`, 36 archivos: README, COMMANDS.md (todos los comandos con
  evidencia), 15 scripts reales verbatim, 12 scripts generalizados,
  docs de arquitectura/plataforma/restauración/lecciones/evidencia.
- **Qué falló:** NO publicado en GitHub: egress de esta VM a
  `api.github.com` muerto (timeout, exit 124). Publicar con
  `./push-to-github.sh` desde un host con egress (HP One, laptop, CI).
- **Pendiente:** unificar con el repo del coordinador `5020a2e8` si
  también construyó uno; no duplicar, quedarse con el más completo.
- **Lección:** el repo se construye local primero y se publica después,
  pero el push hay que verificarlo con `ls-remote`, no con un "Push OK"
  en un log.

## Pendientes al cierre de este changelog (13:49 MST)

1. Arreglar el permiso de `rclone-mirror.conf` en fleet-3 (agente
   `aa07357d`, lanzado 13:49) o liberar la ventana para fleet-4.
2. Empaque en tars de fleet-1 (agente `480aace7`) y aplicar a 3/4/5.
3. S3 grande: relanzar antes de su timeout 17:02 MST con `--checksum`.
4. RDS `accounts-db`: sin rescate — brecha de mayor riesgo.
5. ECR: pull+save de 11 imágenes.
6. Export EBS → Drive: bloqueado por `vmimport`.
7. Credenciales de fleet-4: rescate cifrado aparte, nunca en claro.
8. Publicar el kit en GitHub desde un host con egress.
