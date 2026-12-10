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
