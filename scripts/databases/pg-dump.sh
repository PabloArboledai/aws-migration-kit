#!/bin/bash
# pg-dump.sh — pg_dumpall de Postgres en contenedor Docker, SIN parar nada.
# Uso: ./pg-dump.sh <contenedor> <nombre> [destino-drive]
# Evidencia 2026-12-09 (fleet-3, solo lectura, docker exec):
#  tablero-pg_dumpall.sql.gz 7,9 MiB MD5 3a564068d48eb1f3a62e13464aa68601 ✓
#  proxies-pg_dumpall.sql.gz 969 KiB MD5 b5922bbbab50ab985bc76a0fb53e67de ✓
# Lecciones:
# - El primer intento con usuario `postgres` falló (rol inexistente en
#   tablero): reintentar con el superusuario del contenedor.
# - El listener :5432 con password puede ser el propio contenedor
#   publicado en IP privada: verifica qué contenedor escucha ANTES de
#   inventar un tercer cluster (el "Patroni" del 2026-12-06 era eso).
# - El dumpall Dec 6 de 0 bytes era un intento fallido: un dump de 0
#   bytes NUNCA es un respaldo. Verifica tamaño > 0 y que el gzip descomprima.
# - Los PGDATA físicos también se copian con el disco; el dump es la vía
#   portable y restaurable en otra cuenta.
set -u
CONTAINER="${1:-}"; NAME="${2:-$CONTAINER}"; DEST="${3:-}"
[ -z "$CONTAINER" ] && { echo "Uso: $0 <contenedor> [nombre] [destino-drive]"; exit 2; }
OUT="${OUT:-/opt/fleet-backups/pg_dump-$(date +%Y-%m-%d)}"
mkdir -p "$OUT"
echo "== pg_dumpall $CONTAINER ($NAME) $(date -u +%FT%TZ) =="
# Superusuario del contenedor: prueba postgres, luego el usuario del contenedor.
for user in postgres "$CONTAINER" root; do
  if docker exec "$CONTAINER" pg_dumpall -U "$user" 2>"$OUT/$NAME.err" \
      | gzip > "$OUT/$NAME-pg_dumpall.sql.gz"; then
    echo "dump OK con usuario $user"
    break
  fi
  echo "dump falló con usuario $user (ver $OUT/$NAME.err)"
done
gzip -t "$OUT/$NAME-pg_dumpall.sql.gz" || { echo "gzip CORRUPTO"; exit 1; }
ls -l "$OUT/$NAME-pg_dumpall.sql.gz"
md5sum "$OUT/$NAME-pg_dumpall.sql.gz" | tee "$OUT/$NAME-pg_dumpall.sql.gz.md5"
[ -n "$DEST" ] && {
  RCONF="${RCLONE_CONFIG:-$HOME/.config/rclone/rclone-mirror.conf}"
  rclone --config "$RCONF" copy "$OUT/$NAME-pg_dumpall.sql.gz" "$DEST/" --checksum --retries 5
  got=$(rclone --config "$RCONF" md5sum "$DEST/$NAME-pg_dumpall.sql.gz" 2>/dev/null | awk '{print $1}')
  exp=$(awk '{print $1}' "$OUT/$NAME-pg_dumpall.sql.gz.md5")
  [ "$got" = "$exp" ] && echo "MD5 OK $got" || echo "MD5 DIFIERE got=$got exp=$exp"
}
