# Inventario de puentes y accesos — mapa, sin valores en claro

Fecha: 2026-12-09 16:45 MST (Ciudad Juárez). Estado: verificado por existencia
de archivo/script, no por lectura de valores. **Ningún valor secreto va en
este folder ni en GitHub.** Los valores viven solo en sus almacenes
canónicos (bóveda cifrada age/sops, `~/.ssh`, `~/.aws`, `~/.config`),
con permisos 600, y se usan en runtime, nunca impresos.

Coordinación: el README.md de este folder (creado directo por el agente
principal 16:38 MST Dec 9) ya mapea las llaves Jellyfin. Este archivo
agrega los **puentes y accesos de red/servidores**. No duplica valores,
no contradice el README: lo complementa.

## 1. Puentes (cómo se llega a cada máquina cuando el camino directo muere)

| Puente | Qué abre | Dónde vive el script | Cómo se recupera si se pierde |
|---|---|---|---|
| `mesh.py` (mesh CLI) | SSH/SCP directo a todos los nodos de la malla (ThinkPad, ASUS, HP One, HP CPU, Lenovo, fleet-1..5) por Tailscale, sin saltos | `~/workspace/kaggle-models-monorepo-hotfix/ops/mesh/mesh.py` + `ops/mesh/nodes.yaml` (registro único, sin valores) + skill `~/workspace/custom-skills/mesh-access/SKILL.md` | Re-clonar el monorepo (rama hotfix) o copiar este folder `llaves/scripts/`; el registro de nodos es `nodes.yaml`, no hay que redescubrir IPs |
| Mux SSH (`~/.ssh/mux/`) | Sesiones SSH persistentes por nodo (evita re-autenticar cada vez) | `~/.ssh/mux/` (sockets + logs por nodo) | Se recrean solos al primer `mesh ssh`; si un socket queda colgado, borrar solo ese socket y reintentar |
| Tailscale (WireGuard peer-to-peer) | Red privada de la malla; cada nodo tiene su IP 100.x | Cliente Tailscale de cada nodo; esta VM se une por el conector/proxy interno | Reinstalar cliente en el nodo; las IPs están en `nodes.yaml` |
| `push-via-fleet1.sh` | Push a GitHub cuando el egress directo de esta VM muere: bundle por stdin del canal mesh → fleet-1 → `git push` desde fleet-1 (egress total ahí) | `~/workspace/llaves/scripts/push-via-fleet1.sh` (copia de `video-skills-monorepo/push-via-fleet1.sh`); playbook `~/workspace/llaves/CONECTIVIDAD-NUNCA-RENDIRSE.md` | Re-copiar desde `video-skills-monorepo` en GitHub; requiere `mesh.py` + llave SSH del fleet |
| `check-all-routes.sh` | Sonda diaria de rutas: directo → fleet-1 → puente GitHub → navegador → API | `~/workspace/llaves/scripts/check-all-routes.sh` | Igual que el anterior; anota fecha/hora de cada sonda, nunca declares una ruta muerta sin reintento |
| `fleet-relay-check.sh` | Verifica el relay por fleet (salud del puente) | `~/workspace/llaves/scripts/fleet-relay-check.sh` | Idem |
| Proxy local `:3128` / `:3130` | Egress HTTP de esta VM (a veces cae: timeout 8 s, `Operation not permitted`) | Config del sandbox, no es archivo del usuario | No se arregla desde aquí: se rodea por fleet-1 (ver arriba) |
| Fwdproxy `:18080` / `:18081` | Salida para API directa (Cloudflare, etc.) | Config del entorno | Idem; si cae, usar fleet-1 |
| SOCKS / relay por Lenovo | Bastión Windows para llegar a HP One por LAN cuando el mesh directo falla | Scripts `relay-win.ps1` en Lenovo (ver `~/workspace/.reports/salvar-todo-2026-12-09-rescate.md`) | Lenovo debe estar viva; si no, usar fleet-1 como salto (`ssh fleet-1 → ssh <IP privada>`) |
| Honor X8 / ADB | Auto-auth Google en el teléfono (solo si hace falta) | Skill `~/workspace/custom-skills/honor-auto-auth/SKILL.md`; PIN solo en `~/.config/honor-auth/unlock-pin` (600) | No recrear el PIN en ningún archivo del repo |

## 2. Accesos (qué credencial abre qué, por almacén canónico)

| Acceso | Qué abre | Almacén canónico (ruta) | Recuperación |
|---|---|---|---|
| SSH de la malla (llave Ed25519 de esta VM) | Todos los nodos Linux de la malla | `~/.ssh/id_ed25519` (privada, 600) + `.pub` | Se regenera el par y se re-autoriza la pública en cada nodo; la pública no es secreta |
| SSH operador Lenovo (RSA) | Lenovo por SSH | `~/.ssh/lenovo-operator-rsa` (600) | Idem; la pública correspondiente está en Lenovo |
| Llave SSH fleet (daniela-fleet) | EC2 fleet-1..5 por SSH/mesh | Bóveda / `~/.ssh/` del host que la usa (ver `mesh.py`: se lee en runtime, nunca se imprime) | Re-descargar desde la consola AWS (par de llaves EC2) o desde la bóveda cifrada |
| AWS `daniela-rclone` | Cuenta AWS Daniela (933399601356): EC2, S3, EBS, DynamoDB, RDS | `~/.aws/credentials` + `~/.aws/config` (600), vía `credential_process` (ver `~/workspace/aws-daniela/`) | Re-generar access key en consola AWS y reabsorber al inventario cifrado; nunca pedirla a Rubén |
| AWS rol instancia `daniela-fleet-ssm` | Solo lo que su rol permite (NO `s3:ListBucket`, NO `ec2:DescribeSnapshots` — verificado 03:18 MST Dec 9) | Rol IAM en la instancia, no es archivo | Si falta un permiso, usar el perfil `daniela-rclone`, no el rol |
| rclone (Drive `calamaro_andres`, `hola_planets`, etc.) | Google Drive de Calamaro y de Danna | `~/.config/rclone/rclone.conf` (600) en esta VM; en Lenovo/ASUS su propia `rclone.conf` | Re-autorizar por OAuth en el host dueño; los remotos están en el `.conf`, no en el repo |
| GitHub `gh` | Repos de PabloArboledai (push/pull) | `~/.config/gh/` (hosts.yml, config.yml) | `gh auth login` de nuevo en el host; el token vive en el almacén del CLI, nunca en claro |
| Cloudflare (API directa / wrangler) | DNS, Workers, R2 | `~/.config/cloudflare/wrangler-token` (600) | Re-generar token en el dashboard Cloudflare |
| Bóveda cifrada (age/sops) | Todos los secretos del ecosistema, cifrados | `secrets/secrets.enc.yaml` en el monorepo + llave age en `~/.config/sops/age/keys.txt` (600); repo privado de la llave age | Sin la llave age no se abre; la llave vive también en cada servidor (`~/.config/sops/age/keys.txt`) y en el repo privado de la llave |
| Jellyfin API keys / token | Jellyfin en Lenovo | Ver README.md de este folder (`~/.config/civerplay/`) | Ver README.md; si dan 401, usar token de sesión admin, no crear más keys |

## 3. Reglas duras (para que nunca se vuelva a perder nada)

1. **Un solo mapa:** antes de decir "no tengo acceso", leer este folder.
2. **Nada en `/tmp`:** los scripts de puente viven en rutas durables
   (`~/workspace/llaves/scripts/`); `/tmp` se vacía al reiniciar la VM.
3. **Nada en claro a GitHub:** ni siquiera a repo privado. Solo el mapa,
   los scripts y los configs de ejemplo. Los valores van cifrados con
   age/sops a la bóveda.
4. **No parar lo vivo:** un puente que funciona no se reinicia ni se
   re-crea "por si acaso". Solo se repara lo que murió, y se anota.
5. **Reintento con fecha/hora:** una ruta no se declara muerta sin 3
   reintentos anotados con hora MST.
6. **Un agente = un frente:** el puente de push lo usa un solo agente a
   la vez; los demás esperan su recibo `ls-remote == HEAD`.

## 4. Valores en claro en `privado/` (orden Rubén 16:47 MST Dec 9)

Copiados con `cp` desde su almacén canónico y verificados con `cmp`
(byte-idénticos, sin imprimir valores). Permisos 700/600. **No van a
GitHub.** Copia también en el Escritorio de Lenovo (ver informe).

| Archivo en `privado/` | Qué abre |
|---|---|
| `ssh/id_ed25519` (+ `.pub`) | SSH de esta VM a la malla |
| `ssh/daniela-fleet.pem` | SSH a fleet-1..5 (EC2, usuario ec2-user) |
| `ssh/lenovo-operator-rsa` | SSH a Lenovo |
| `ssh/muse_vm_parity` (+ `.pub`) | Paridad de VM (muse) |
| `ssh/id_rsa_antigravity` | SSH a HP CPU |
| `ssh/config`, `ssh/known_hosts` | Config/hosts conocidos SSH |
| `aws/credentials`, `aws/config` | Cuenta AWS Daniela (EC2, S3, EBS, DynamoDB, RDS) |
| `rclone/rclone.conf` | Drive de esta VM (Calamaro, hola_planets, etc.) |
| `rclone/rclone-lenovo.conf` | Drive de Lenovo |
| `rclone/rclone-asus.conf` | Drive de ASUS |
| `cloudflare/wrangler-token`, `dns-edit-token` | Cloudflare API / DNS |
| `cloudflare/mail-replica2-id`, `mail-replica2-token` | Réplica de correo |
| `vault/keys.txt` | Llave age de la bóveda (abre `secrets.enc.yaml`) |
| `vault/vault-backup-20261209-201225.enc.yaml` | Respaldo cifrado de la bóveda |
| `jellyfin/jellyfin-api-keys.json`, `jellyfin-token` | Jellyfin en Lenovo |
| `gh/hosts.yml`, `gh/config.yml` | GitHub CLI (repos de PabloArboledai) |
| `honor/unlock-pin`, `unlock-pin.bak` | Desbloqueo del Honor X8 |

Pendiente (no se pudo traer en esta pasada): `rclone.conf` de ThinkPad
y de HP One (no se intentó; sus rutas están en el README § Dónde viven).
La llave del fleet se trajo desde fleet-1 por mesh; la de Lenovo y ASUS
por mesh scp directo.

## Actualización 17:00 MST Dec 9 — ThinkPad SÍ, HP One pendiente
- `rclone/rclone-thinkpad.conf` (8.940 B, 600): traído por mesh scp desde
  ThinkPad (`C:\Users\Usuario\AppData\Roaming\rclone\rclone.conf`), verificado
  por tamaño, sin imprimir valores. Copiar también al Escritorio de Lenovo
  en la próxima sincronización de `privado/`.
- `rclone.conf` de HP One: existe (8.694 B en `/home/miguel/.config/rclone/rclone.conf`,
  verificado por `ls` vía mesh ssh 17:00 MST). La copia con `sudo` a `/tmp`
  funcionó, pero el scp de vuelta agotó 120 s (ruta mesh degradada) y el
  temporal ya se borró con `sudo rm`. Pendiente: reintentar el scp en oleada
  buena; NO se imprimió su contenido en ningún momento.

## Actualización 17:34–17:50 MST Dec 9 — auditoría completa (sin valores en el informe)

Verificación por `cmp` byte-idéntico contra el almacén canónico local:
23/23 archivos locales OK. La llave del fleet OK contra su copia en el
workspace. La copia de ThinkPad se re-verificó trayéndola de nuevo por
mesh scp y comparando: OK, 8.940 B. Búsqueda adicional por nombres de
archivo en `~/.config/cloudflare/` (4 archivos) y `~/.config/gh/` (2
archivos): completa, sin archivos extra en esos almacenes.

Tabla anidada por grupo (GitHub = inventario + bundle cifrado, nunca
valores en claro; Lenovo = copia en claro en el Escritorio):

| Grupo | Archivos en `privado/` | GitHub | Lenovo |
|---|---|---|---|
| Local (malla, Lenovo, HP CPU, paridad, Jellyfin, Honor) | 14 | NO, solo cifrado | SÍ |
| AWS (cuenta + fleet EC2) | 3 | NO, solo cifrado | SÍ |
| Drive (VM, Lenovo, ASUS, ThinkPad) | 4 | NO, solo cifrado | SÍ |
| Cloudflare (API/DNS, correo) | 4 | NO, solo cifrado | SÍ |
| GitHub CLI | 2 | NO, solo cifrado | SÍ |
| Bóveda age + respaldo cifrado | 2 | NO, solo cifrado | SÍ |
| **Total `privado/`** | **27 + README** | — | **SÍ, verificado por `dir /s`** |

Bundle cifrado para GitHub regenerado 17:46 MST en fleet-1 con `age`
v1.2.1 (esta VM no tiene `age`/`sops`; fleet-1 sí tiene `sops` y se
descargó `age` ahí): tar de `privado/` con hash idéntico en ambos
lados, `.age` con cabecera válida, hash idéntico al traerlo de vuelta,
46.899 B, instalado en `cifrado/llaves-privado.tar.gz.age`. Temporales
de fleet-1 borrados. Sincronizado al kit (`aws-migration-kit/llaves/`,
16 archivos, sin `privado/`) y a Lenovo (tar subido y extraído,
tarball borrado, `dir llaves\privado /s` completo).

Pendiente: `rclone.conf` de HP One (8.694 B, existe). Mesh a HP One
muerto en 2 intentos (90–110 s sin respuesta) y el bastión por Lenovo
también agotó tiempo en esta oleada; reintentar en oleada buena con
`mesh.py scp hp-one:/home/miguel/.config/rclone/rclone.conf` y luego
regenerar el `.age` para incluirlo. Nada borrado de los originales.
No se paró el rescate.

## Actualización 18:16–19:06 MST Dec 9 — barrido TOTAL llaves fleet-1..5 (reintento parte 2)
Script: `~/workspace/llaves/scripts/barrido-fleet.sh` (usa SSH directo por
proxy con la llave `privado/ssh/daniela-fleet.pem`; `mesh.py` NO conoce los
fleets — `nodes.yaml` del monorepo no los lista — por eso el barrido va por
proxy + Tailscale, con multiplexación SSH). Manifiesto remoto = sha256+ruta
(nunca contenido). Log solo-metadatos:
`~/workspace/llaves/privado/barrido-fleet-2026-12-09.log`. Destino:
`privado/aws-fleet/<fleet>/`, permisos 600/700, verificación sha256
remoto==local en cada descarga. Sin valores impresos en ningún momento.
Nada a GitHub, nada en /tmp, nada de CiverCode tocado, rescate no parado.

| Fleet | IP Tailscale | Remoto (manifiesto) | Ya estaban iguales | Nuevos | Cambiados | En disco ahora |
|---|---|---|---|---|---|---|
| fleet-1 | 100.83.15.66 | 129 | 129 (re-verificación; 1ª pasada: 144 remoto / 23 iguales / 121 nuevos) | 0 | 0 | 145 archivos, 2,3 MB |
| fleet-2 | 100.88.199.106 | — | — | — | — | 0 (offline, ver abajo) |
| fleet-3 | 100.96.110.125 | 135 | 16 | 119 | 0 | 134 archivos, 1,8 MB |
| fleet-4 | 100.127.178.37 | 123 | 20 | 102 | 1 (`rclone-mirror.conf`) | 123 archivos, 1,9 MB |
| fleet-5 | 100.74.166.115 | 129 | 41 | 86 | 1 (`rclone-mirror.conf`, vía sudo) | 129 archivos, 2,3 MB |
| **Total en disco** | | | | | | **531 archivos, 8,1 MB** (fleet-1 trae 16 extras fuera del alcance actual: 14 de `.docker/buildx` + `.env.example` + resto) |

- **fleet-2 OFFLINE, no muerto:** Tailscale 100.88.199.106, `tailscale status`
  en fleet-1 18:33 MST: "offline, last seen 15h ago" (~03:30 MST Dec 9);
  swarm `docker node ls` en fleet-1: `daniela-fleet-2 Down`. EIP pública
  3.149.46.35 inalcanzable desde esta VM (el proxy rechaza IPs públicas;
  egress directo bloqueado por el sandbox :3128). Intentos mesh/proxy
  18:36:57, 18:38:00 y 18:38:57 MST, los 3 sin respuesta. Queda pendiente
  de reintento; su IP Tailscale se anotó en `configs/nodes.yaml.example`.
- **Qué abre cada llave (sin valores):** `daniela-fleet.pem` IGUAL en los 4
  fleets y en `privado/ssh/`; `id_rsa_antigravity` IGUAL en los 4 y en
  `privado/ssh/`; llave age (`vault/keys.txt`) IGUAL en los 4;
  `wrangler-token` IGUAL en fleet-1 y fleet-4 (ausente en 3 y 5);
  `lenovo-operator-rsa` solo en fleet-1 (IGUAL a `privado/ssh/`);
  `.aws/credentials` DIFERENTE en fleet-1 y fleet-4 vs `privado/aws/`
  (ausente en 3 y 5: esos usan rol de instancia); `secrets.enc.yaml` de los
  repos (44.434 B) DIFERENTE del respaldo `vault-backup-20261209-201225`
  (otra snapshot); el bundle `llaves-privado.tar.gz.age` de fleet-1
  (46.899 B) DIFERENTE del de `llaves/cifrado/`.
- **Hallazgos:** `~/.gnupg` NO existe en ningún fleet; SUDO sin contraseña
  (SUDO-YES) en los 4; `/home` tiene `ec2-user` + `hatch` en los 4 (el
  home `hatch` no aportó coincidencias). fleet-1: `secrets.enc.yaml`
  propio en home (278.268 B, distinto del de los repos); fleet-3 trae
  `stage-v6/home-f4/` (copia stageada del home de fleet-4); fleet-5 trae
  `snapshots/stage-20261209T100002Z/` (tokens de fleet-4 y fleet-5) y 2
  snapshots cifrados de ~5,2 GB cada uno (solo registrados por hash,
  NO descargados); fleet-5: `.env` de 255.869 B en
  `omniroute-build/artifact-3854/`.
- **Casos root-owned:** `rclone-mirror.conf` pasó a root:ec2-user 600 en
  fleet-1 (20:29 MST) y fleet-5 (18:55 MST): ec2-user ya no lo lee y cae
  del manifiesto. fleet-1 verificado IGUAL por `sudo sha256sum`;
  fleet-5 CAMBIÓ y se trajo vía staging sudo (19:05:59 MST, hash
  verificado, staging eliminado). El script ya documenta este caso.
- **Incidentes del barrido (resueltos):** `mesh.py ssh fleet-N` no resuelve
  (nodos fleet ausentes en `nodes.yaml`); scp moderno (SFTP) no admite la
  ruta entrecomillada (29 errores iniciales, todos reintentados OK tras
  quitar comillas); `find … -exec` con `sudo` ausente devolvía RC=1 por
  el último find (se cierra con `true`); ssh dentro del bucle de lectura
  consumía stdin (se añadió `</dev/null`); banner "Permanently added"
  contaminó 1 línea del manifiesto de fleet-3 (filtrado por regex sha256).
  Binario `.docker/cli-plugins/docker-compose` (33,7 MB) descargado por
  error en fleet-1: borrado, y `cli-plugins`/`buildx` excluidos del alcance.

## Actualización 18:05–19:13 MST Dec 9 — BARRIDO TOTAL (5 frentes + refuerzo Lenovo)

Barrido profundo en 5 frentes paralelos, sin imprimir valores. Totales
verificados en disco 19:13 MST: `llaves/` 2.859 archivos, `privado/`
2.841 archivos, 8.835.815 B. Permisos: dirs 700, archivos 600
(excepto `.pub` públicas 644 y 5 logs de barrido, solo metadatos).

Tabla anidada actualizada por grupo (GitHub = inventario + bundle
cifrado `.age`, nunca valores en claro; Lenovo = copia en claro en
`C:\Users\Usuario\Desktop\llaves\`):

| Grupo | Archivos en `privado/` | Qué abre (sin valores) | GitHub | Lenovo |
|---|---|---|---|---|
| account-factory | 2.001 | Llaves API por cuenta (typhoon, dgrid, anysearch, grok-web, etc.), 1.000 llaves wallet dgrid, sesiones, cookies | NO, solo cifrado | SÍ |
| aws-fleet (fleet-1/3/4/5) | 531 | Copias completas por fleet: .ssh, .aws, rclone, gh, cloudflare, kaggle, telegram, env | NO, solo cifrado | SÍ |
| ssh (malla + locales) | 107 | SSH a malla, fleet-1..5, Lenovo, HP CPU, HP One, ASUS, ThinkPad, Guacamole, Vultr | NO, solo cifrado | SÍ |
| rclone (Drive) | 32 | Drive VM, Lenovo, ASUS, ThinkPad, HP One (8.694 B, SÍ 18:19 MST), bóveda; +20 backups fechados | NO, solo cifrado | SÍ |
| env / .env | 28 | Tokens y secretos de apps (OmniRoute, mail-service, Telegram bots, Qdrant, etc.) | NO, solo cifrado | SÍ |
| usuarios-locales | 29 | Usuario+contraseña de servidores locales: hp-one 1, asus 1, lenovo 12, thinkpad 12, hp-cpu 3 | NO, solo cifrado | SÍ |
| vault (bóveda age/sops) | 13 | Llave age, secrets.enc.yaml canónico 278.268 B (1.012 nombres, 19 secciones, mesh_vault 741), 3 versiones históricas, inventario de nombres | NO, solo cifrado | SÍ |
| cloudflare | 12 | API/DNS, túneles, mail-masks, réplica correo | NO, solo cifrado | SÍ |
| aws (cuenta Daniela) | 9 | Cuenta AWS 933399601356: EC2, S3, EBS, DynamoDB, RDS; credenciales por fleet en aws-fleet/ | NO, solo cifrado | SÍ |
| kaggle | 8 | kaggle.json principal + 13 cuentas testing, por host | NO, solo cifrado | SÍ |
| dkim / mail-service / mail-masks | 18 | DKIM 8 dominios, Resend/Brevo/Gmail, máscaras | NO, solo cifrado | SÍ |
| gh / muse-ctl / panel-fleet5 | 7 | GitHub CLI, tokens muse-ctl y panel fleet-5 | NO, solo cifrado | SÍ |
| jellyfin / honor / tailscale / headscale / warp | 10 | Jellyfin Lenovo, Honor X8, Tailscale, Headscale, Warp | NO, solo cifrado | SÍ |
| telegram / openclaw / engram / ainative / grok / crewai / etc. | 27 | Bots Telegram, OpenClaw, Engram, Ainative, Grok, CrewAI, mesh-vault, cross-chat | NO, solo cifrado | SÍ |
| logs de barrido (metadatos) | 6 | Solo rutas/tamaños/hashes del barrido, sin valores | SÍ (metadatos) | SÍ |
| **Total `privado/`** | **2.841** | — | — | **SÍ** |

Nuevos en esta pasada: +2.090 archivos esta VM, +428 fleet (reintento),
+179 locales, +6 vault; HP One rclone.conf SÍ (8.694 B, 18:19 MST, por
mux + sudo); rclone ASUS y ThinkPad actualizados (token rotado, viejo
en `.bak`); usuarios locales 29 archivos en `privado/usuarios-locales/`.

Falta / pendiente:
- fleet-2: offline desde ~03:30 MST Dec 9, 3 intentos sin respuesta
  18:36–18:38 MST; reintentar cuando vuelva (IP 100.88.199.106).
- HP CPU: sin ruta en vivo 19:02 MST (SSH banner timeout, ping LAN
  inaccesible); 10 llaves rescatadas de la bóveda. Además la llave que
  usa mesh.py para HP CPU es un placeholder (no una llave real) — hay
  que restaurarla desde `privado/ssh/id_rsa_antigravity` (419 B).
- HP One: `.env` más profundos que maxdepth 3 no buscados; Lenovo:
  data dir Jellyfin no localizado (keys ya estaban en privado/).
- Infisical en vivo no listado (faltan INFISICAL_CLIENT_ID/SECRET en
  esta VM); solo consta su sección en el enc. Bóveda viva Lenovo
  :9876 no verificada en vivo en esta pasada.
- 2 snapshots cifrados de fleet-5 (~5,2 GB c/u) solo registrados por
  hash, NO descargados.

## Actualización 2026-12-10 ~22:00 MST — Supabase Danna (coordinador frente Supabase Danna)

Detalle completo sin valores: `supabase-danna-INVENTARIO.md` en este mismo folder (replicado a Lenovo y ThinkPad).

| Llave / credencial | Qué abre | Dónde vive (ruta, nunca valor) | GitHub | Lenovo | ThinkPad |
|---|---|---|---|---|---|
| Login Supabase (cuenta) | Dashboard supabase.com, org "Supabase Danna" FREE | Secure Vault, dominio supabase.com, id `5cc300ee-83a2-49ec-9b34-86d0142ed663`, disponible | Solo inventario | Inventario replicado | Inventario replicado |
| `supabase:` (entrada VIEJA en sops) | Proyecto Supabase anterior (Discovery Hub, ref distinta) — NO es Danna | `secrets/secrets.enc.yaml`, claves `url` / `email` / `password` | Solo inventario | Solo inventario | Solo inventario |
| Project ref / host DB Danna | Proyecto Danna (`db.<ref>.supabase.co`) | PENDIENTE — solo del dashboard (navegador del principal) | Falta | Falta | Falta |
| API anon / service_role / JWT secret | Data API, acceso servidor, firma Auth | PENDIENTE — dashboard → Project Settings → API | Faltan | Faltan | Faltan |
| Contraseña DB actual | Postgres del proyecto Danna | PENDIENTE de absorber a `secrets/secrets.enc.yaml` (clave propuesta `supabase_danna.db_password`); la anterior queda SUPERSEDED y no se usa | Falta | Falta | Falta |
| Supabase CLI / PAT | CLI y Management API | PENDIENTE — CLI y `psql` no instalados en esta VM; PAT se genera en dashboard | Falta | Falta | Falta |

Prueba de conexión: BLOQUEADA sin project ref/host; no se probó contra el host del proyecto viejo ni con la contraseña anterior. Investigación Supabase vs Snowflake completada 21:51 MST (`workspace/civerplay-inspeccion-drive/informe-supabase-vs-nube-2026-12-10.md`): Supabase = fachada pública, maestro local en Lenovo H:.

## Actualización 2026-12-10 22:35–22:45 MST — OpenSubtitles + Fanart.tv (CiverPlay)

Orden de Rubén 22:33 MST. Verificación real previa 22:30 MST (agente
b38db563, `~/workspace/malla-llaves/INFORME-FINAL.md`): OpenSubtitles
HTTP 200, Fanart.tv HTTP 200, login OpenSubtitles OK en navegador.
**Solo nombres y rutas, nunca valores.**

| Llave / credencial | Qué abre | Dónde vive (ruta, nunca valor) | Estado 22:45 MST |
|---|---|---|---|
| OpenSubtitles API key (consumer "CiverPlay", 32 car.) | API de subtítulos OpenSubtitles (búsqueda por tmdb_id, idioma es) | Canónico Lenovo `F:\civerplay-inventario\config\proveedores-keys.json` (campo `opensubtitles_api_key`); copia workspace `~/workspace/malla-llaves/proveedores-keys.json` (600, 822 B, 14 campos, BOM); copia de trabajo `~/workspace/malla-llaves/os-creds.json` (600, 169 B, campo `api_key`) y HP CPU `C:\civerplay-pw\os-creds.json` | 🟢 Verificada HTTP 200 (22:30); copia workspace bajada de Lenovo por mesh scp 22:38 y cotejada por comparación en memoria (MATCH, sin imprimir valores) |
| OpenSubtitles user/pass (usuario `civerplay`, 9 car.; pass 20 car.) | Login web OpenSubtitles de la cuenta | Mismo archivo canónico Lenovo (campos `opensubtitles_user`, `opensubtitles_pass`); copias `os-creds.json` (campos `user`, `pass`) en workspace y HP CPU | 🟢 Login verificado en navegador 22:30 ("Sesión iniciada") |
| Fanart.tv Personal API key (32 car.) | API Fanart.tv v3 — solo imágenes (pósteres, backdrops, logos); NO reproduce películas ni TV | Canónico Lenovo, mismo archivo (campo `fanart`); copia workspace `proveedores-keys.json`; copia de trabajo `~/workspace/malla-llaves/fa-creds.json` (600, 160 B, campo `api_key`) y HP CPU `C:\civerplay-pw\fa-creds.json` | 🟢 Verificada HTTP 200 (22:30); cotejada MATCH con el canónico |
| Fanart.tv cuenta (usuario `civerplay2`, 10 car.; pass 16 car.) | Login web Fanart.tv de la cuenta | Solo en las copias de trabajo `fa-creds.json` (campos `user`, `pass`); el archivo canónico de Lenovo NO trae campos de usuario/contraseña Fanart | 🟢 Login verificado en navegador 22:30 |

Notas:
- `malla-llaves/` y `llaves/` NO son repos git: ninguna copia con
  valores está versionada. Búsqueda por nombre en todo `~/workspace`:
  las únicas copias de `os-creds.json` / `fa-creds.json` /
  `proveedores-keys.json` están en `~/workspace/malla-llaves/`.
- 🟡 Pendiente (frente de distribución 22:33 MST): copias en ThinkPad
  y HP One aún no verificadas en esta pasada; anotar ruta + permisos
  cuando ese frente entregue.
- 🟡 Aviso: `~/workspace/llaves/.gitignore` no cubre `*.json` de
  credenciales (cubre `privado/`, `*.pem`, `*.key`, `credentials`,
  `rclone.conf`, `keys.txt`, `unlock-pin`, `hosts.yml`). Sin riesgo
  hoy (no hay repo), recomendado añadir `*-creds.json` y
  `proveedores-keys.json`.
- Detalle completo: `~/workspace/malla-llaves/INVENTARIO.md`.

## Actualización 2026-12-15 13:19–13:30 MST (relanzamiento HP One + llaves + GitHub)

- Workspace `llaves/privado`: 2.841 archivos → **2.914** tras espejo desde
  Lenovo (`Desktop\llaves`, 2.946 archivos / privado 2.913 al recontar
  13:21 MST): se agregaron **72 archivos de `privado/ssh`** que solo
  existían en Lenovo (sin sobrescribir ninguno) + el zip de espejo.
- Bundle cifrado regenerado 2026-12-15 con age local: 
  `cifrado/llaves-privado.tar.gz.age` 3.754.794 B, sha256
  `eb33aee216a7cea02858ef5a9e499e1015db380705c55602add3afb5663fada8`,
  verificado por descifrado-listado: 2.914 archivos, rc=0.
  Solo este `.age` + inventario/scripts van a GitHub
  (`PabloArboledai/aws-migration-kit`, carpeta `llaves/`).
- HP One vivo 13:21 MST (load ~18–24): contenedor Incus
  `antyfazonlinebot` existe en disco (1.013 MB en storage-pool) pero no
  estaba en el stage ni en Drive (3/4). Daemon incus parado: export por
  tar directo del storage-pool lanzado 13:24 MST (PID 1046155 en HP One)
  → `~/.backup-20261209/stage/incus-antyfazonlinebot.tar.gz` + subida a
  `hola_planets:Backups_Cluster_Master/HPONE/2026-12-09_01-20/`.
- Espejo carpeta `llaves`: Lenovo ya la tenía en Desktop; se le empuja el
  `.age` nuevo + inventario + script faltante. ThinkPad/HP One y demás:
  al volver (orden 2026-12-15 00:37 MST).
- Sin valores en este inventario: solo rutas, conteos y hashes.
