#!/bin/bash
# verify-drive.sh — Verificación por hash ANTES de dar nada por salvado.
# Un envío solo se da por ENTREGADO con triple evidencia:
#  1. rclone copy rc=0, 2. rclone check rc=0 (MD5 local = Drive),
#  3. tamaño en Drive = tamaño local.
# Un 202/accepted/message_id solo es aceptación, nunca entrega.
# Uso: ./verify-drive.sh --local DIR --remote 'remote:ruta/' [--manifest OUT.json]
# Escribe un manifiesto JSON que es la ÚNICA llave que abre el borrado
# en teardown/delete-one-by-one.sh. Sin manifiesto verificado, no hay borrado.
set -u
LOCAL=""; REMOTE=""; MANIFEST=""
while [ $# -gt 0 ]; do case "$1" in
  --local) LOCAL="$2"; shift 2;; --remote) REMOTE="$2"; shift 2;;
  --manifest) MANIFEST="$2"; shift 2;; *) shift;;
esac; done
[ -z "$LOCAL" ] || [ -z "$REMOTE" ] && { echo "Uso: $0 --local DIR --remote 'remote:ruta/' [--manifest OUT.json]"; exit 2; }
RCONF="${RCLONE_CONFIG:-$HOME/.config/rclone/rclone-mirror.conf}"
echo "== verify $LOCAL -> $REMOTE $(date -u +%FT%TZ) =="
rclone --config "$RCONF" check "$LOCAL" "$REMOTE" --one-way
CHECK_RC=$?
LOCAL_SIZE=$(du -sb "$LOCAL" | cut -f1)
REMOTE_SIZE=$(rclone --config "$RCONF" size "$REMOTE" --json 2>/dev/null | grep -o '"bytes":[0-9]*' | cut -d: -f2)
echo "check_rc=$CHECK_RC local_bytes=$LOCAL_SIZE remote_bytes=${REMOTE_SIZE:-?}"
VERIFIED=false
[ "$CHECK_RC" -eq 0 ] && [ -n "$REMOTE_SIZE" ] && [ "$LOCAL_SIZE" = "$REMOTE_SIZE" ] && VERIFIED=true
echo "VERIFIED=$VERIFIED"
if [ -n "$MANIFEST" ]; then
  printf '{\n  "local": "%s",\n  "remote": "%s",\n  "check_rc": %s,\n  "local_bytes": %s,\n  "remote_bytes": %s,\n  "verified": %s,\n  "verified_at_utc": "%s"\n}\n' \
    "$LOCAL" "$REMOTE" "$CHECK_RC" "$LOCAL_SIZE" "${REMOTE_SIZE:-null}" "$VERIFIED" "$(date -u +%FT%TZ)" > "$MANIFEST"
  echo "manifiesto en $MANIFEST"
fi
$VERIFIED
