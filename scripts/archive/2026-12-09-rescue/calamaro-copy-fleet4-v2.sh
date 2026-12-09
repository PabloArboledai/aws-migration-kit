#!/bin/bash
# Copia Drive->Drive chunks fleet-4 a Calamaro — v2 (con cooldown + probe anti-429)
# v1 paró 02:46 MST: chunk 08 dio 429 en Calamaro a las 02:44 (throttle de la
# cuenta, igual que hola_planets). v2: cooldown 30 min, probe 10 MB antes de
# cada chunk (si 429: espera 10 min, máx 6 intentos), bwlimit 15M, pausa 300 s.
# Reanuda: salta chunks ya OK en results-calamaro.txt. No re-lee el disco.
# Log: calamaro-copy-v2.log  Resultados: results-calamaro.txt (se comparte con v1)
CFG="$HOME/.config/rclone/rclone-mirror.conf"
SRC="hola_planets:Backups_Cluster_Master/fleet-4/2026-12-09"
DST="calamaro_andres:Backups_Cluster_Master/AWS/fleet-4/2026-12-09"
WORK="$HOME/fleet4-backup-work"
LOG="$WORK/calamaro-copy-v2.log"
RES="$WORK/results-calamaro.txt"
echo "INICIO CALAMARO-COPY-v2 $(TZ=America/Ciudad_Juarez date '+%F %T %Z') cooldown 30 min por 429 02:44" | tee -a "$LOG"
sleep 1800
echo "COOLDOWN terminado $(TZ=America/Ciudad_Juarez date '+%F %T %Z')" | tee -a "$LOG"
probe() {
  local n=0
  while [ "$n" -lt 6 ]; do
    n=$((n+1))
    echo "probe intento $n $(TZ=America/Ciudad_Juarez date '+%F %T %Z')" | tee -a "$LOG"
    head -c 10485760 /dev/urandom | timeout 300 rclone rcat --config "$CFG" --bwlimit 15M "$DST/_probe/probe-10m.bin" >> "$LOG" 2>&1
    if [ "$?" -eq 0 ]; then
      timeout 120 rclone delete --config "$CFG" "$DST/_probe/probe-10m.bin" >> "$LOG" 2>&1
      echo "probe OK" | tee -a "$LOG"
      return 0
    fi
    echo "probe FAIL (429?) espera 600 s" | tee -a "$LOG"
    sleep 600
  done
  return 1
}
copy_chunk() {
  local file="$1" md5exp="$2"
  grep -q "^$file OK" "$RES" 2>/dev/null && { echo "salto $file (ya OK)" | tee -a "$LOG"; return 0; }
  probe || { echo "$file FAIL probe-429" >> "$RES"; return 1; }
  echo "== chunk $file inicio $(TZ=America/Ciudad_Juarez date '+%F %T %Z') ==" | tee -a "$LOG"
  timeout 5400 rclone copy --config "$CFG" --checksum --bwlimit 15M --drive-chunk-size 64M \
    --retries 3 --low-level-retries 5 --timeout 300s --stats 60s \
    "$SRC/$file" "$DST/" >> "$LOG" 2>&1
  local rc=$?
  echo "rclone rc=$rc $file" | tee -a "$LOG"
  if [ "$rc" -ne 0 ]; then echo "$file FAIL rclone_rc=$rc" >> "$RES"; return 1; fi
  local md5dst
  md5dst=$(timeout 300 rclone md5sum --config "$CFG" "$DST/$file" 2>/dev/null | awk '{print $1}')
  echo "md5 esperado=$md5exp dst=$md5dst" | tee -a "$LOG"
  if [ "$md5dst" = "$md5exp" ]; then echo "$file OK $md5dst" >> "$RES"; echo "OK $file" | tee -a "$LOG";
  else echo "$file FAIL md5 dst=$md5dst exp=$md5exp" >> "$RES"; echo "FAIL md5 $file" | tee -a "$LOG"; return 1; fi
  return 0
}
copy_chunk "08-opt-fleet-backups.tar" "63cf84384a8c35c9bb3dc0969948cbab"
sleep 300
copy_chunk "03-opt-migracion-fleet-3.tar" "ea27dbec9793a93057a09026dd77afdc"
sleep 300
copy_chunk "01-opt-migracion-fleet-1.tar" "ab6a82270b1386f741a754065553910d"
sleep 300
copy_chunk "09-home-ec2-user.tar" "49020e2c99d3e46156c4e4696994bf7f"
echo "FIN CALAMARO-COPY-v2 $(TZ=America/Ciudad_Juarez date '+%F %T %Z')" | tee -a "$LOG"
cat "$RES" | tee -a "$LOG"
