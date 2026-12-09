#!/bin/bash
# rescate-v6.sh — Rescate AWS a Calamaro Andrés, escritor único desde fleet-3
# Lanzado 2026-12-09 ~12:30 MST por subagente desbloqueo-rescate (sesión 707a1691).
# Por qué fleet-3: fleet-4 (IP 3.130.94.139) lleva con HTTP 429 de Google desde
# 01:54 MST; v3 (05:29-10:23) falló 0/6 piezas de 6-28 GiB en esa IP pese a
# probe 10 MB OK. fleet-3 (IP 3.13.126.231) está ocioso (load 0,35), tiene
# rclone + config copiada de fleet-4 por VPC, y su probe 10 MB a Calamaro
# pasó al intento 1 (12:19 MST). v6 es el ÚNICO uploader desde la IP fleet-3.
# NO se toca nada en fleet-4 (v5 a hola_planets y S3 grande a Calamaro siguen
# corriendo) ni en HP One (civercode S3 a Calamaro sigue). Solo rclone copy,
# nunca sync. Nada parado, nada encendido, nada borrado.
# Piezas de 1 GiB: probe 10 MB antes de cada pieza, bwlimit 8M, transfers 1,
# pausa 120 s entre piezas, reintento con backoff 600 s (máx 3 por pieza).
set -u
CFG="$HOME/.config/rclone/rclone-mirror.conf"
DEST="calamaro_andres:Backups_Cluster_Master/AWS"
STAGE="$HOME/stage-v6"
LOG="$HOME/rescate-v6.log"
RES="$HOME/rescate-v6-results.txt"
F4="ec2-user@172.31.34.77"
KEY="$HOME/.ssh/daniela-fleet.pem"
BWLIMIT="8M"
PAUSE=120
MAXB=$((1024*1024*1024))
mkdir -p "$STAGE/batches" "$STAGE/parts" "$STAGE/pg"
exec >>"$LOG" 2>&1
echo "== v6 inicio $(TZ=America/Ciudad_Juarez date '+%F %T %Z') fleet-3 $(curl -s --max-time 10 https://checkip.amazonaws.com) =="
echo "v6 START $(date -u +%FT%TZ)" >>"$RES"

probe() {
  head -c 10485760 /dev/urandom > /tmp/v6-probe.bin 2>/dev/null
  if rclone --config "$CFG" copy /tmp/v6-probe.bin "$DEST/probe-v6/" --timeout 120s --retries 1 --low-level-retries 2 >>"$LOG" 2>&1; then
    rclone --config "$CFG" delete "$DEST/probe-v6/v6-probe.bin" --timeout 60s >>"$LOG" 2>&1 || true
    rm -f /tmp/v6-probe.bin; return 0
  fi
  rm -f /tmp/v6-probe.bin; return 1
}
wait_probe() {
  local i=1
  while [ $i -le 6 ]; do
    if probe; then echo "probe OK intento $i $(TZ=America/Ciudad_Juarez date '+%T')"; return 0; fi
    echo "probe FAIL intento $i/6 $(TZ=America/Ciudad_Juarez date '+%T') — duermo 600s"
    sleep 600; i=$((i+1))
  done
  echo "probe FAIL tras 6 intentos — sigo con reintentos rclone"
  return 1
}
md5_local() { md5sum "$1" 2>/dev/null | awk '{print $1}'; }
upload_file() { # $1=archivo local $2=destino remoto (dir)
  local f="$1" d="$2" base md5exp md5got att=1
  d="${d%/}"; d="${d%/.}"  # sin doble slash: rclone md5sum no resuelve "pg//archivo"
  base=$(basename "$f"); md5exp=$(md5_local "$f")
  while [ $att -le 3 ]; do
    wait_probe || true
    if rclone --config "$CFG" copy "$f" "$d/" --checksum --bwlimit "$BWLIMIT" --transfers 1 --retries 3 --low-level-retries 5 --timeout 300s --stats 120s >>"$LOG" 2>&1; then
      # md5sum en Drive puede tardar/no responder tras subir (propagación/429):
      # reintentar la lectura 3 veces antes de declarar diferencia.
      md5got=""
      for _try in 1 2 3; do
        md5got=$(timeout 120 rclone --config "$CFG" md5sum "$d/$base" 2>/dev/null | awk '{print $1}')
        [ -n "$md5got" ] && break
        echo "$base md5sum vacío intento $_try/3 — espero 30s"
        sleep 30
      done
      if [ "$md5got" = "$md5exp" ]; then
        echo "$base OK md5=$md5got $(TZ=America/Ciudad_Juarez date '+%T')"; echo "$d/$base OK $md5got" >>"$RES"; return 0
      fi
      echo "$base COPIED-PERO-MD5-DIFIERE got=$md5got exp=$md5exp"
    else
      echo "$base FAIL intento $att $(TZ=America/Ciudad_Juarez date '+%T')"
    fi
    att=$((att+1)); sleep 120
  done
  echo "$base FAIL-3-INTENTOS" >>"$RES"; echo "$base FAIL-3-INTENTOS $(TZ=America/Ciudad_Juarez date '+%T')"
  sleep $PAUSE; return 1
}
# upload_tree $1=dir_local $2=dest_sub: archivos <=1GiB en lotes --files-from,
# archivos >1GiB partidos en 1 GiB y subidos como piezas con manifiesto.
upload_tree() {
  local src="$1" sub="$2" name list big
  name=$(echo "$sub" | tr '/' '_')
  list="$STAGE/batches/$name.list"
  echo "== tree $src -> $sub $(TZ=America/Ciudad_Juarez date '+%T') =="
  (cd "$src" && find . -type f -printf '%s\t%P\n' 2>/dev/null | sort -k2 > "$list")
  echo "tree $sub archivos=$(wc -l < "$list") bytes=$(awk -F'\t' '{s+=$1} END {print s}' "$list")"
  # 1) archivos grandes: split + upload_file por pieza
  big=$(awk -F'\t' -v m=$MAXB '$1>m {print $2}' "$list")
  if [ -n "$big" ]; then
    echo "$big" | while IFS= read -r rel; do
      local partdir="$STAGE/parts/$name/$(dirname "$rel")"
      mkdir -p "$partdir"
      split -b $MAXB -d "$src/$rel" "$partdir/$(basename "$rel").part-"
      for p in "$partdir/$(basename "$rel").part-"*; do
        [ -f "$p" ] || continue
        upload_file "$p" "$DEST/$sub/_parts/$(dirname "$rel")" || true
        echo "$(basename "$p") <= $rel md5=$(md5_local "$p")" >>"$STAGE/parts/$name-MANIFEST.txt"
      done
      rm -f "$partdir/$(basename "$rel").part-"*
    done
    upload_file "$STAGE/parts/$name-MANIFEST.txt" "$DEST/$sub/_parts/" || true
  fi
  # 2) archivos <=1GiB en lotes --files-from
  awk -F'\t' -v m=$MAXB '$1<=m {print $2}' "$list" > "$list.small"
  local batch="$STAGE/batches/$name.batch" acc=0 n=0
  rm -f "$batch"
  while IFS= read -r rel; do
    local sz
    sz=$(stat -c%s "$src/$rel" 2>/dev/null || echo 0)
    if [ $((acc+sz)) -gt $MAXB ] && [ $n -gt 0 ]; then
      upload_batch "$batch" "$src" "$sub" || true
      rm -f "$batch"; acc=0; n=0
    fi
    echo "$rel" >> "$batch"; acc=$((acc+sz)); n=$((n+1))
  done < "$list.small"
  [ $n -gt 0 ] && upload_batch "$batch" "$src" "$sub" || true
  rm -f "$batch"
  rclone --config "$CFG" check "$src" "$DEST/$sub/" --one-way --timeout 300s >>"$LOG" 2>&1
  echo "tree $sub check_rc=$? $(TZ=America/Ciudad_Juarez date '+%T')"; echo "$sub tree check_rc=$?" >>"$RES"
  sleep $PAUSE
}
upload_batch() { # $1=batchfile $2=srcroot $3=destsub
  local batch="$1" src="$2" sub="$3" att=1
  while [ $att -le 3 ]; do
    wait_probe || true
    if rclone --config "$CFG" copy --files-from "$batch" "$src" "$DEST/$sub/" --checksum --bwlimit "$BWLIMIT" --transfers 1 --checkers 4 --retries 3 --low-level-retries 5 --timeout 300s --stats 120s >>"$LOG" 2>&1; then
      if rclone --config "$CFG" check --files-from "$batch" "$src" "$DEST/$sub/" --one-way --timeout 300s >>"$LOG" 2>&1; then
        echo "batch $sub $(wc -l < "$batch")f OK $(TZ=America/Ciudad_Juarez date '+%T')"; echo "$sub batch $(wc -l < "$batch")f OK" >>"$RES"; sleep $PAUSE; return 0
      fi
      echo "batch $sub check FAIL intento $att"
    else
      echo "batch $sub copy FAIL intento $att $(TZ=America/Ciudad_Juarez date '+%T')"
    fi
    att=$((att+1)); sleep 600
  done
  echo "$sub batch FAIL-3-INTENTOS $(wc -l < "$batch")f" >>"$RES"; sleep $PAUSE; return 1
}
stage_tree() { # $1=ruta en fleet-4 $2=nombre local $3=destsub
  local f4src="$1" name="$2" sub="$3"
  echo "== stage $f4src -> $name $(TZ=America/Ciudad_Juarez date '+%T') =="
  rm -rf "$STAGE/$name"; mkdir -p "$STAGE/$name"
  rsync -a --partial --bwlimit=20000 -e "ssh -i $KEY -o StrictHostKeyChecking=accept-new -o ConnectTimeout=15" "$F4:$f4src/" "$STAGE/$name/" >>"$LOG" 2>&1
  echo "stage $name rsync_rc=$? bytes=$(du -sb "$STAGE/$name" | awk '{print $1}') $(TZ=America/Ciudad_Juarez date '+%T')"
  upload_tree "$STAGE/$name" "$sub"
  rm -rf "$STAGE/$name" "$STAGE/parts/$name"*
  echo "stage $name liberado $(TZ=America/Ciudad_Juarez date '+%T')"
}

# --- Fase 1: dumps Postgres fleet-3 (local, sin staging) ---
echo "== fase1 pg_dump $(TZ=America/Ciudad_Juarez date '+%T') =="
sudo -n docker exec 83e89dc389c4 pg_dump -U tablero -d tablero > "$STAGE/pg/tablero-tablero.sql" 2>>"$LOG"
sudo -n docker exec 83e89dc389c4 pg_dump -U tablero -d tablero_merge_src > "$STAGE/pg/tablero-tablero_merge_src.sql" 2>>"$LOG"
sudo -n docker exec 83e89dc389c4 pg_dump -U tablero -d postgres > "$STAGE/pg/tablero-postgres.sql" 2>>"$LOG"
sudo -n docker exec 7de10dc50858456135da371eda17e780784af078ee790355882f5d60ff6e6590 pg_dump -U postgres -d proxies_db > "$STAGE/pg/proxies-proxies_db.sql" 2>>"$LOG"
sudo -n docker exec 7de10dc50858456135da371eda17e780784af078ee790355882f5d60ff6e6590 pg_dump -U postgres -d postgres > "$STAGE/pg/proxies-postgres.sql" 2>>"$LOG"
for f in "$STAGE"/pg/*.sql; do
  gzip -f "$f"; echo "$(basename "$f").gz rows COPY=$(zcat "$f.gz" | grep -c '^COPY ' || true) bytes=$(stat -c%s "$f.gz")" >>"$RES"
  upload_file "$f.gz" "$DEST/fleet-3/2026-12-09/pg/" || true
done

# --- Fase 2: contenido consolidado fleet-4 (rsync VPC -> lotes 1 GiB -> Calamaro) ---
stage_tree "/opt/migracion/fleet-3" "fleet-3-coll" "fleet-3/2026-12-09/tree"
stage_tree "/opt/migracion/fleet-1" "fleet-1" "fleet-1/2026-12-09/tree"
stage_tree "/opt/fleet-backups" "fleet-backups" "fleet-4/2026-12-09/tree-fleet-backups"
stage_tree "/home/ec2-user" "home-f4" "fleet-4/2026-12-09/tree-home"
stage_tree "/opt/migracion/fleet-2" "fleet-2" "fleet-2/2026-12-09/tree"
stage_tree "/opt/migracion/fleet-5" "fleet-5" "fleet-5/2026-12-09/tree"

# --- Fase 3: disco propio fleet-3 (best effort, tar 1 GiB + MD5) ---
echo "== fase3 own-disk fleet-3 $(TZ=America/Ciudad_Juarez date '+%T') =="
mkdir -p "$STAGE/own"
sudo -n tar --one-file-system --warning=no-file-changed --exclude='*/stage-v6' --exclude='*/.cache' -cf - /home/ec2-user /etc /opt 2>>"$LOG" | split -b $MAXB -d - "$STAGE/own/fleet-3-own.tar.part-"
for p in "$STAGE"/own/fleet-3-own.tar.part-*; do [ -f "$p" ] && upload_file "$p" "$DEST/fleet-3/2026-12-09/own-disk/" || true; done
sudo -n docker volume ls --format '{{.Name}}' > "$STAGE/own/docker-volumes.txt" 2>>"$LOG"
upload_file "$STAGE/own/docker-volumes.txt" "$DEST/fleet-3/2026-12-09/own-disk/" || true

echo "== v6 fin $(TZ=America/Ciudad_Juarez date '+%F %T %Z') =="
echo "v6 END $(date -u +%FT%TZ)" >>"$RES"
rclone --config "$CFG" copy "$RES" "$DEST/fleet-3/2026-12-09/" --timeout 120s >>"$LOG" 2>&1 || true
