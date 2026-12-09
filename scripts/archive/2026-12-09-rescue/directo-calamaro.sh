#!/bin/bash
# directo-calamaro.sh — Rescate DIRECTO fleet-4 (+ árbol fleet-2) a Calamaro Andrés
# Lanzado 2026-12-09 ~12:45 MST por subagente rescate-directo (sesión 039381ac).
# Origen: disco vivo fleet-4. Destino: calamaro_andres:Backups_Cluster_Master/AWS-933399601356/2026-12-09_03-15-MST/
# Reglas: solo rclone copy, nunca sync; nada parado, nada reiniciado, nada borrado (ni en fleet-4 ni en fleet-2);
# v5 (hola, PID 233473) y S3 grande (PID 240344) NO se tocan. Sin tars en disco (41 GiB libres).
# COMPUERTA DOBLE antes de cada pieza (ver SINGLE-WRITER-v6.txt 12:25 MST):
#   (a) probe 10 MB a Calamaro OK, (b) v6 en fleet-3 INACTIVO (ningún rclone->calamaro corriendo allí).
#   Si alguna falla: duermo 600 s y reintento (máx 48 ciclos ~8 h), NO martilleo.
# EXCLUSIONES DE CREDENCIALES (nunca subir valores secretos a un Drive de terceros):
#   home/root: .aws .ssh .kaggle .git-credentials .gnupg .docker .config .cloudflare .cloudflared
#              .telegram .openclaw .local — y en /etc: llaves host ssh, ssl/private, shadow.
#   /data/discovery-web y árboles: **/.env* **/*.pem **/*.key
# fleet-5 NO se copia aquí (su propio destino; v3 lo intentó y falló por 429).
# fleet-2: primero siembra server-side desde el árbol parcial viejo (.../AWS/fleet-2/2026-12-09/tree/,
#   5,2 GiB verificados) al destino nuevo; luego copy directo desde disco con --checksum (salta lo ya presente).
set -u
CFG="$HOME/.config/rclone/rclone-mirror.conf"
LOG="$HOME/fleet4-backup-work/directo-calamaro.log"
RES="$HOME/fleet4-backup-work/results-directo.txt"
EXCL="$HOME/fleet4-backup-work/directo-exclude.txt"
DEST="calamaro_andres:Backups_Cluster_Master/AWS-933399601356/2026-12-09_03-15-MST"
OLD_F2="calamaro_andres:Backups_Cluster_Master/AWS/fleet-2/2026-12-09/tree"
F3="ec2-user@3.13.126.231"
F3KEY="$HOME/.ssh/daniela-fleet.pem"
exec >>"$LOG" 2>&1
echo "== directo inicio $(date '+%Y-%m-%d %H:%M:%S %Z') =="
echo "directo START $(date -u +%FT%TZ)" >>"$RES"

cat >"$EXCL" <<'EOF'
/.aws/**
/.ssh/**
/.kaggle/**
/.git-credentials
/.gnupg/**
/.docker/**
/.config/**
/.cloudflare/**
/.cloudflared/**
/.telegram/**
/.openclaw/**
/.local/**
/ssh/ssh_host_*_key
/ssl/private/**
/shadow
/gshadow
/shadow-
/gshadow-
/**/.env
/**/.env.*
/**/*.pem
/**/*.key
EOF

probe() { # 0 = ok
  head -c 10485760 /dev/urandom > /tmp/directo-probe.bin 2>/dev/null
  if rclone --config "$CFG" copy /tmp/directo-probe.bin "$DEST/fleet-4/_probe/" --timeout 120s --retries 1 --low-level-retries 2 >>"$LOG" 2>&1; then
    rclone --config "$CFG" delete "$DEST/fleet-4/_probe/directo-probe.bin" --timeout 60s >>"$LOG" 2>&1 || true
    rm -f /tmp/directo-probe.bin
    return 0
  fi
  rm -f /tmp/directo-probe.bin
  return 1
}

v6_idle() { # 0 = ningún rclone->calamaro en fleet-3
  ssh -i "$F3KEY" -o StrictHostKeyChecking=no -o ConnectTimeout=15 "$F3" \
    "ps aux | grep 'rclone.*calamaro' | grep -v grep | wc -l" 2>/dev/null | grep -qx 0
}

wait_window() { # espera compuerta doble, máx 48 x 600 s
  local i=1
  while [ $i -le 48 ]; do
    if probe; then
      echo "probe OK ciclo $i $(date '+%H:%M:%S')"
      if v6_idle; then echo "v6 IDLE ciclo $i $(date '+%H:%M:%S') — ventana ABIERTA"; return 0; fi
      echo "probe OK pero v6 ACTIVO ciclo $i — duermo 600s"
    else
      echo "probe FAIL (429?) ciclo $i/48 $(date '+%H:%M:%S') — duermo 600s"
    fi
    sleep 600
    i=$((i+1))
  done
  echo "VENTANA NO SE ABRIÓ tras 48 ciclos — salgo BLOQUEADO"
  echo "BLOCKED ventana-no-abierta $(date -u +%FT%TZ)" >>"$RES"
  return 1
}

copy_tree() { # $1=origen $2=subdestino $3=sudo? ("" o "sudo")
  local src="$1" sub="$2" sudo="$3"
  echo "== tree $src -> $sub $(date '+%H:%M:%S') =="
  du -sh "$src" 2>/dev/null | sed 's/^/  local-size: /'
  if ! wait_window; then echo "BLOCKED ventana-no-abierta antes de $sub"; echo "BLOCKED $sub $(date -u +%FT%TZ)" >>"$RES"; exit 1; fi
  if [ -n "$sudo" ]; then
    sudo -n rclone --config "$CFG" copy "$src" "$DEST/$sub/" --checksum --exclude-file "$EXCL" \
      --bwlimit 5M --transfers 1 --checkers 2 --retries 10 --low-level-retries 8 \
      --timeout 300s --stats 300s --drive-stop-on-upload-limit
  else
    rclone --config "$CFG" copy "$src" "$DEST/$sub/" --checksum --exclude-file "$EXCL" \
      --bwlimit 5M --transfers 1 --checkers 2 --retries 10 --low-level-retries 8 \
      --timeout 300s --stats 300s --drive-stop-on-upload-limit
  fi
  local rc=$?
  echo "tree $sub copy_rc=$rc $(date '+%H:%M:%S')"
  echo "$sub tree copy_rc=$rc" >>"$RES"
  if [ $rc -eq 0 ]; then
    if [ -n "$sudo" ]; then
      sudo -n rclone --config "$CFG" check "$src" "$DEST/$sub/" --one-way --exclude-file "$EXCL" --timeout 300s >>"$LOG" 2>&1
    else
      rclone --config "$CFG" check "$src" "$DEST/$sub/" --one-way --exclude-file "$EXCL" --timeout 300s >>"$LOG" 2>&1
    fi
    local crc=$?
    echo "tree $sub check_rc=$crc $(date '+%H:%M:%S')"
    echo "$sub tree check_rc=$crc" >>"$RES"
    rclone --config "$CFG" size "$DEST/$sub/" 2>/dev/null | sed 's/^/  remote-size: /'
  fi
  sleep 300
}

# --- fleet-4 por área (fleet-2 y fleet-5 fuera de /opt/migracion aquí) ---
copy_tree "/etc"                        "fleet-4/etc"                   "sudo"
copy_tree "/var/lib/docker/volumes"    "fleet-4/var-lib-docker-volumes" "sudo"
copy_tree "/root"                      "fleet-4/root"                  "sudo"
copy_tree "/home/ec2-user"             "fleet-4/home-ec2-user"         ""
copy_tree "/opt/fleet-backups"         "fleet-4/opt-fleet-backups"     ""
copy_tree "/opt/migracion/fleet-1"     "fleet-4/opt-migracion/fleet-1" ""
copy_tree "/opt/migracion/fleet-3"     "fleet-4/opt-migracion/fleet-3" ""
copy_tree "/opt/migracion/manifiestos" "fleet-4/opt-migracion/manifiestos" ""
copy_tree "/data/discovery-web"        "fleet-4/data-discovery-web"    ""

# --- fleet-2: siembra server-side desde árbol parcial viejo, luego directo desde disco ---
echo "== fleet-2 siembra server-side $OLD_F2 -> $DEST/fleet-2/ $(date '+%H:%M:%S') =="
rclone --config "$CFG" copy "$OLD_F2" "$DEST/fleet-2/" --checksum --transfers 1 --checkers 2 \
  --retries 6 --low-level-retries 8 --timeout 300s --stats 300s --drive-stop-on-upload-limit >>"$LOG" 2>&1
seed_rc=$?
echo "fleet-2 seed_rc=$seed_rc $(date '+%H:%M:%S')"
echo "fleet-2 seed_rc=$seed_rc" >>"$RES"
copy_tree "/opt/migracion/fleet-2" "fleet-2" ""

echo "== directo fin $(date '+%Y-%m-%d %H:%M:%S %Z') =="
echo "directo END $(date -u +%FT%TZ)" >>"$RES"
