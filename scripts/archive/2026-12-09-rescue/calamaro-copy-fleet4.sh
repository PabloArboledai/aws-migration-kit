#!/bin/bash
# Copia Drive->Drive de los chunks fleet-4 YA verificados en hola_planets
# a calamaro_andres:Backups_Cluster_Master/AWS/fleet-4/2026-12-09/
# No re-lee el disco de fleet-4 (no compite con el tar v4 salvo ancho de banda).
# Pausa 300 s entre chunks + bwlimit 20M para no provocar 429 en Calamaro.
# Log: /home/ec2-user/fleet4-backup-work/calamaro-copy.log
# Resultados: /home/ec2-user/fleet4-backup-work/results-calamaro.txt
CFG="$HOME/.config/rclone/rclone-mirror.conf"
SRC="hola_planets:Backups_Cluster_Master/fleet-4/2026-12-09"
DST="calamaro_andres:Backups_Cluster_Master/AWS/fleet-4/2026-12-09"
WORK="$HOME/fleet4-backup-work"
LOG="$WORK/calamaro-copy.log"
RES="$WORK/results-calamaro.txt"
echo "INICIO CALAMARO-COPY $(TZ=America/Ciudad_Juarez date '+%F %T %Z')" | tee -a "$LOG"
copy_chunk() {
  local file="$1" md5exp="$2"
  echo "== chunk $file inicio $(TZ=America/Ciudad_Juarez date '+%F %T %Z') ==" | tee -a "$LOG"
  timeout 3600 rclone copy --config "$CFG" --checksum --bwlimit 20M --drive-chunk-size 64M \
    --retries 3 --low-level-retries 5 --timeout 300s --stats 60s \
    "$SRC/$file" "$DST/" >> "$LOG" 2>&1
  local rc=$?
  echo "rclone rc=$rc $file" | tee -a "$LOG"
  if [ "$rc" -ne 0 ]; then echo "$file FAIL rclone_rc=$rc" >> "$RES"; return 1; fi
  local md5dst
  md5dst=$(timeout 300 rclone md5sum --config "$CFG" "$DST/$file" 2>/dev/null | awk '{print $1}')
  echo "md5 esperado=$md5exp dst=$md5dst" | tee -a "$LOG"
  if [ "$md5dst" = "$md5exp" ]; then
    echo "$file OK $md5dst" >> "$RES"
    echo "OK $file" | tee -a "$LOG"
  else
    echo "$file FAIL md5 dst=$md5dst exp=$md5exp" >> "$RES"
    echo "FAIL md5 $file" | tee -a "$LOG"
    return 1
  fi
  return 0
}
# orden: de menor a mayor (05 ya es probe efectivo por su tamaño)
copy_chunk "05-opt-migracion-resto.tar" "d93c4600f39a46b3eb7b0a6ee1097d4c"
sleep 300
copy_chunk "08-opt-fleet-backups.tar" "63cf84384a8c35c9bb3dc0969948cbab"
sleep 300
copy_chunk "03-opt-migracion-fleet-3.tar" "ea27dbec9793a93057a09026dd77afdc"
sleep 300
copy_chunk "01-opt-migracion-fleet-1.tar" "ab6a82270b1386f741a754065553910d"
sleep 300
copy_chunk "09-home-ec2-user.tar" "49020e2c99d3e46156c4e4696994bf7f"
echo "FIN CALAMARO-COPY $(TZ=America/Ciudad_Juarez date '+%F %T %Z')" | tee -a "$LOG"
cat "$RES" | tee -a "$LOG"
