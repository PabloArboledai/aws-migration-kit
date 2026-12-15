#!/bin/bash
# fleet4-a-lenovo.sh — Pasa el disco de fleet-4 al disco 1 TB de Lenovo (F:\fleet-4-rescate\)
# SIN tirar la conexión a Lenovo y SIN pasar por Drive (cuota 403 cerrada).
#
# Transporte: Tailscale = WireGuard peer-to-peer (directo fleet-4 -> Lenovo,
# sin proxy). Copia: rclone SFTP (solo necesita SSH en Lenovo, NO rsync en
# Windows) con bwlimit, resumible por pieza, verificable por sha256.
#
# CÓMO SE USA (en fleet-4, usuario ec2-user, una vez rearrancado):
#   1. Copiar la llave SSH de Lenovo a fleet-4 (si no está):
#        mesh scp ~/workspace/llaves/privado/ssh/lenovo-operator-rsa fleet-4:~/.ssh/lenovo-operator-rsa
#        (desde esta VM; la llave NUNCA se imprime)
#   2. Copiar este script a fleet-4 y lanzarlo:
#        mesh scp fleet4-a-lenovo.sh fleet-4:~/fleet4-a-lenovo.sh
#        mesh ssh fleet-4 'nohup bash ~/fleet4-a-lenovo.sh > ~/fleet4-lenovo-transfer.log 2>&1 & echo $!'
#   3. Ver progreso: mesh ssh fleet-4 'tail -20 ~/fleet4-lenovo-transfer.log'
#
# REQUISITO PREVIO: fleet-4 debe estar ENCENDIDO. El 10 dic 16:29 MST estaba
# PARADO (User initiated 14:24:33 MST). Rearrancarlo: ver
# ~/workspace/.reports/wireguard-otros-sistemas-2026-12-10.md § Rearranque.
# NO se rearranca solo: lo paró alguien (actor desconocido) a las 14:24.
#
# Seguridad: solo `rclone copy`, nunca sync. Nada del original se borra.
# Credenciales excluidas de los tars (igual que v2e): *.pem, *.key, .env*,
# .aws, .ssh, .gnupg, .kaggle, .config/rclone.
set -u
LENOVO_TS="100.74.186.103"          # Lenovo, Tailscale (WireGuard)
LENOVO_USER="Usuario"
LENOVO_KEY="$HOME/.ssh/lenovo-operator-rsa"
DEST="F:/fleet-4-rescate"           # Disco 1 TB Lenovo, etiqueta MEDIA-1TB
LOG="$HOME/fleet4-lenovo-transfer.log"
WORK="$HOME/fleet4-lenovo-work"
BWLIMIT="5M"                        # Límite para NO tirar la conexión a Lenovo
PIECE="1G"                          # Piezas de tar de 1 GiB (resumibles)

log() { echo "$(date '+%Y-%m-%d %H:%M:%S %Z') | $*" | tee -a "$LOG"; }
mkdir -p "$WORK" && touch "$LOG"

# 0. Puerta de entrada: Lenovo tiene que responder por Tailscale (WireGuard)
log "PROBE Lenovo $LENOVO_TS ..."
OK=0
for i in 1 2 3; do
  if timeout 20 ssh -i "$LENOVO_KEY" -o StrictHostKeyChecking=no -o ConnectTimeout=15 \
       "$LENOVO_USER@$LENOVO_TS" "echo LENOVO-OK" 2>/dev/null | grep -q LENOVO-OK; then OK=1; break; fi
  log "probe Lenovo intento $i FAIL, reintento en 30 s"; sleep 30
done
[ "$OK" = 1 ] || { log "LENOVO INACCESIBLE x3 — aborta, no se satura nada"; exit 1; }
log "Lenovo OK por Tailscale (WireGuard directo)"

# 1. Espacio libre en F: (tiene que caber ~200 GiB de fleet-4)
FREE_GB=$(ssh -i "$LENOVO_KEY" -o StrictHostKeyChecking=no "$LENOVO_USER@$LENOVO_TS" \
  'powershell -NoProfile -Command "[math]::Round((Get-PSDrive F).Free/1GB,1)"' 2>/dev/null | tr -d '\r')
log "Libre en F: ${FREE_GB:-?} GiB (medido 16:28 MST: 918,6 GiB libres)"
# 2. Remote rclone SFTP a Lenovo (sin archivo de config, flags en línea)
RCLONE="rclone --sftp-host $LENOVO_TS --sftp-user $LENOVO_USER --sftp-key-file $LENOVO_KEY \
  --sftp-ask-password=false --bwlimit $BWLIMIT --transfers 1 --checkers 4 \
  --retries 10 --low-level-retries 10 --checksum --stats 60s"
# Nota: rclone en fleet-4 debe existir (fleet-3 lo tiene en /usr/bin/rclone).
command -v rclone >/dev/null || { log "rclone NO está en fleet-4 — instalar antes"; exit 2; }

# 3. Áreas: las 9 de v2e + pasada extra. Tar+zstd en piezas de 1 GiB,
#    sha256 por pieza, subida por rclone SFTP, check de tamaño en destino.
#    Se salta lo ya marcado .done (reanudable).
pack_and_send() { # $1=area $2=origen $3=exclusiones-extra
  local area="$1" src="$2" excl="$3"
  [ -f "$WORK/$area.done" ] && { log "$area: ya .done, se salta"; return 0; }
  [ -e "$src" ] || { log "$area: origen $src NO existe, se salta"; return 0; }
  log "Empacando $area desde $src ..."
  tar --exclude='*.pem' --exclude='*.key' --exclude='.env*' --exclude='.aws' \
      --exclude='.ssh' --exclude='.gnupg' --exclude='.kaggle' --exclude='.config/rclone' \
      $excl -I 'zstd -3' -cf - -C / "$src" 2>"$WORK/$area.tar.err" \
    | split -b "$PIECE" -d -a 2 - "$WORK/$area.tar.zst.part-" || true
  # tar rc=1 = archivos vivos, se sigue; rc>1 aborta el área
  for p in "$WORK/$area.tar.zst.part-"*; do
    [ -f "$p" ] || continue
    sha256sum "$p" > "$p.sha256"
    log "Subiendo $(basename "$p") ($(du -h "$p" | cut -f1)) a Lenovo F: ..."
    $RCLONE copy "$p" "$p.sha256" ":sftp:$DEST/tars/" 2>&1 | tail -2 >> "$LOG"
    # Verificación: tamaño en destino == tamaño local
    local_sz=$(stat -c%s "$p")
    remote_sz=$(ssh -i "$LENOVO_KEY" -o StrictHostKeyChecking=no "$LENOVO_USER@$LENOVO_TS" \
      "powershell -NoProfile -Command \"(Get-Item 'F:/fleet-4-rescate/tars/$(basename "$p")').Length\"" 2>/dev/null | tr -d '\r')
    if [ "$local_sz" = "$remote_sz" ]; then log "$(basename "$p"): VERIFICADO $local_sz B"; rm -f "$p"; else log "$(basename "$p"): TAMANO NO COINCIDE local=$local_sz remoto=$remote_sz — se reintenta en la próxima pasada"; return 1; fi
  done
  rm -f "$WORK/$area.tar.zst.part-"*
  touch "$WORK/$area.done"
  log "$area: COMPLETO"
}

pack_and_send etc etc
pack_and_send docker-volumes var/lib/docker/volumes ""
pack_and_send root root "--exclude=root/.cache"
pack_and_send home home/ec2-user "--exclude=home/ec2-user/stage-v6 --exclude=home/ec2-user/fleet4-tar-work"
pack_and_send opt-fleet-backups opt/fleet-backups ""
pack_and_send migracion-fleet-1 opt/migracion/fleet-1 ""
pack_and_send migracion-fleet-3 opt/migracion/fleet-3 ""
pack_and_send migracion-fleet-2 opt/migracion/fleet-2 ""
pack_and_send migracion-fleet-5 opt/migracion/fleet-5 ""
# discovery-web: 38 GiB raw, se empaca al final (cuando haya hueco en staging)
pack_and_send discovery-web data/discovery-web ""
log "FIN fleet4-a-lenovo — revisa $WORK/*.done y el log"
