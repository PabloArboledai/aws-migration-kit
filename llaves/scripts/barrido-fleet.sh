#!/bin/bash
# barrido-fleet.sh — Barrido TOTAL de llaves en fleet-1..5 por mesh/proxy.
# SOLO metadatos en salida/log: rutas, tamaños, sha256. NUNCA contenido.
# Descarga archivos nuevos/distintos a ~/workspace/llaves/privado/aws-fleet/<fleet>/
# verificando byte-idéntico (sha256 remoto == local), permisos 600/700.
# Uso: barrido-fleet.sh [fleet-1|fleet-2|fleet-3|fleet-4|fleet-5|all]
set -u
BASE=~/workspace/llaves/privado/aws-fleet
KEY=~/workspace/llaves/privado/ssh/daniela-fleet.pem
PROXY=~/workspace/llaves/scripts/proxy_connect.py
LOG=~/workspace/llaves/privado/barrido-fleet-2026-12-09.log
SSH_OPTS=(-i "$KEY" -o StrictHostKeyChecking=accept-new -o BatchMode=yes -o ConnectTimeout=90 -o ProxyCommand="python3 $PROXY %h %p" -o ControlMaster=auto -o ControlPath="$HOME/workspace/llaves/privado/.mux-%r@%h:%p" -o ControlPersist=600)
mkdir -p "$BASE"
chmod 700 "$BASE"
touch "$LOG"; chmod 600 "$LOG"

now_mst() { TZ=America/Ciudad_Juarez date '+%Y-%m-%d %H:%M:%S MST'; }
say() { echo "[$(now_mst)] $*" | tee -a "$LOG"; }

# IP por fleet: Tailscale donde se conoce; fleet-2 solo EIP pública conocida.
ip_of() {
  case "$1" in
    fleet-1) echo 100.83.15.66 ;;
    fleet-2) echo 100.88.199.106 ;;
    fleet-3) echo 100.96.110.125 ;;
    fleet-4) echo 100.127.178.37 ;;
    fleet-5) echo 100.74.166.115 ;;
  esac
}

# NOTA 2026-12-09: archivos root-owned 600 (p. ej. .config/rclone/rclone-mirror.conf
# en fleet-1/fleet-5) NO entran al manifiesto (ec2-user no los lee; sha256sum
# falla en silencio). Verificar aparte con: sudo -n sha256sum <ruta> y, si
# difiere de la copia local, traerlo vía staging sudo (install -m 600 -o
# ec2-user) + scp + rm del staging. No usar /tmp.
# Manifiesto remoto: hash + ruta relativa a /home/ec2-user (o absoluta /opt,/srv,/root).
remote_manifest() {
  local ip="$1"
  timeout 150 ssh "${SSH_OPTS[@]}" "ec2-user@$ip" '
set -u
H=/home/ec2-user
# 1) directorios que guardan secretos (contenido completo, nombres+hash; sin .git)
find "$H" -type f \( -path "$H/.ssh/*" -o -path "$H/.aws/*" -o -path "$H/.kaggle/*" -o -path "$H/.gnupg/*" -o -path "$H/.cloudflare/*" -o -path "$H/.docker/*" -o -path "$H/.config/rclone/*" -o -path "$H/.config/gh/*" -o -path "$H/.config/cloudflare/*" -o -path "$H/.config/sops/*" -o -path "$H/.config/github/*" \) ! -path "*/.git/*" ! -path "$H/.docker/cli-plugins/*" ! -path "$H/.docker/buildx/*" -exec sha256sum {} + 2>/dev/null
# 2) patrones de nombre en todo el home ec2-user (maxdepth 5) y en /home/hatch (cláusula fleet-wide: cualquier secrets.enc.yaml/vault/llave); sin .git, sin *.example/*.sample
find "$H" /home/hatch -maxdepth 5 -type f \( -name "*.pem" -o -name "*.key" -o -name ".env*" -o -name "*.env" -o -name "*token*" -o -name "*secret*" -o -name "secrets.enc.yaml" -o -name ".netrc" -o -name "*vault*" -o -name "*.age" \) ! -path "*/.git/*" ! -path "*/node_modules/*" ! -name "*.example" ! -name "*.sample" -exec sha256sum {} + 2>/dev/null
# 3) /opt y /srv
find /opt /srv -maxdepth 4 -type f \( -name "*secret*" -o -name "secrets.enc.yaml" -o -name "*.pem" -o -name "*.key" \) ! -path "*/.git/*" -exec sha256sum {} + 2>/dev/null
if sudo -n true 2>/dev/null; then find /root -maxdepth 3 -type f \( -name "*.pem" -o -name "*.key" -o -name "secrets.enc.yaml" -o -name "*token*" \) -exec sha256sum {} + 2>/dev/null; fi
echo "---META---"
ls -ld "$H"/.ssh "$H"/.aws "$H"/.config "$H"/.kaggle "$H"/.gnupg "$H"/.cloudflare 2>&1
ls /home 2>/dev/null
sudo -n true 2>/dev/null && echo SUDO-YES || echo SUDO-NO
echo "---SYMLINKS---"
find "$H" -maxdepth 4 -type l \( -path "$H/.ssh/*" -o -path "$H/.aws/*" -o -path "$H/.config/*" -o -path "$H/.kaggle/*" \) -printf "%p -> %l\n" 2>/dev/null
true
' 2>&1
}

dl_one() { # $1=ip $2=remote-path $3=local-path
  local ip="$1" rp="$2" lp="$3"
  mkdir -p "$(dirname "$lp")"
  chmod 700 "$(dirname "$lp")" 2>/dev/null
  # scp moderno usa SFTP (sin shell remoto): el path va SIN comillas;
  # comillas literales se vuelven parte del nombre y dan "No such file".
  timeout 150 scp "${SSH_OPTS[@]}" "ec2-user@$ip:$rp" "$lp" </dev/null 2>>"$LOG"
  return $?
}

sweep_fleet() {
  local fleet="$1"
  local ip="$2"
  local dest="$BASE/$fleet"
  mkdir -p "$dest"; chmod 700 "$dest"
  say "== $fleet ($ip) INICIO =="
  local man
  man=$(mktemp -p "$BASE" ".man-$fleet.XXXXXX")  # dentro de privado/, no /tmp
  chmod 600 "$man"
  local ok=0 attempt=1
  while [ $attempt -le 3 ]; do
    remote_manifest "$ip" > "$man.raw" 2>/dev/null
    if grep -q '^---META---$' "$man.raw"; then
      # separar manifiesto (antes de ---META---) de metadatos
      sed -n '1,/^---META---$/p' "$man.raw" | sed '$d' | grep -E '^[0-9a-f]{64}  ' > "$man"
      sort -u -o "$man" "$man"
      sed -n '/^---META---$/,$p' "$man.raw" > "$man.meta"
      if [ -s "$man" ]; then ok=1; break; fi
      say "$fleet intento $attempt: manifiesto vacío, reintento"
    else
      say "$fleet intento $attempt: sin respuesta/ssh falló"
    fi
    attempt=$((attempt+1)); sleep 5
  done
  rm -f "$man.raw"
  if [ $ok -ne 1 ]; then
    say "$fleet: FALLÓ tras 3 intentos ($(now_mst)) — no se declara muerto, queda pendiente"
    rm -f "$man" "$man.raw" "$man.meta"; return 1
  fi
  local n_remote n_new n_same n_changed n_skip
  n_remote=$(wc -l < "$man")
  n_new=0; n_same=0; n_changed=0; n_skip=0
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    local hash="${line%% *}" rp="${line#* }"
    rp="${rp# }"  # sha256sum separa con 2 espacios en modo texto; normalizar
    # ruta local: relativa a /home/ec2-user, o absoluta bajo _abs/
    local rel
    case "$rp" in
      /home/ec2-user/*) rel="${rp#/home/ec2-user/}" ;;
      *) rel="_abs${rp}" ;;
    esac
    local lp="$dest/$rel"
    # Guardia de tamaño: archivos .age >100 MB (snapshots cifrados del sistema)
    # se registran pero no se descargan.
    if [[ "$rel" == *.age ]]; then
      local sz
      sz=$(timeout 60 ssh "${SSH_OPTS[@]}" "ec2-user@$ip" "stat -c%s -- '$rp' 2>/dev/null" </dev/null 2>/dev/null || echo 0)
      if [ "${sz:-0}" -gt 104857600 ]; then
        say "$fleet GRANDE-SKIP: $rel ($sz B, sha256 $hash) — snapshot cifrado del sistema, no llave; solo registro, no se descarga"
        n_skip=$((n_skip+1))
        continue
      fi
    fi
    if [ -f "$lp" ]; then
      local lh
      lh=$(sha256sum "$lp" | cut -d' ' -f1)
      if [ "$lh" = "$hash" ]; then n_same=$((n_same+1)); continue; fi
      say "$fleet CAMBIÓ: $rel (local difiere, se re-descarga)"
      n_changed=$((n_changed+1))
    else
      n_new=$((n_new+1))
    fi
    if dl_one "$ip" "$rp" "$lp"; then
      local lh2
      lh2=$(sha256sum "$lp" | cut -d' ' -f1)
      if [ "$lh2" = "$hash" ]; then
        chmod 600 "$lp"
        say "$fleet NUEVO/OK: $rel ($(stat -c%s "$lp") B, sha256 verificado)"
      else
        say "$fleet ERROR-HASH: $rel (sha256 local != remoto, se conserva local y se revisa)"
      fi
    else
      say "$fleet ERROR-SCP: $rel (no se pudo descargar)"
    fi
  done < "$man"
  # permisos de directorios
  find "$dest" -type d -exec chmod 700 {} + 2>/dev/null
  find "$dest" -type f -exec chmod 600 {} + 2>/dev/null
  say "$fleet RESUMEN: remoto=$n_remote ya-estaban-iguales=$n_same nuevos=$n_new cambiados=$n_changed grandes-skip=$n_skip"
  # metadatos (sin valores)
  say "$fleet META:"; sed 's/^/  /' "$man.meta" >> "$LOG"
  rm -f "$man" "$man.meta"
  say "== $fleet ($ip) FIN =="
  return 0
}

TARGETS="${1:-all}"
case "$TARGETS" in
  all) for f in fleet-1 fleet-2 fleet-3 fleet-4 fleet-5; do sweep_fleet "$f" "$(ip_of "$f")"; done ;;
  fleet-*) sweep_fleet "$TARGETS" "$(ip_of "$TARGETS")" ;;
  *) echo "uso: $0 [fleet-N|all]" >&2; exit 2 ;;
esac
say "BARRIDO COMPLETO $(now_mst)"
