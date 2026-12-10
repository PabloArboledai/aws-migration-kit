#!/usr/bin/env bash
# generar-cifrado.sh — crea la versión cifrada de privado/ para GitHub.
# Se corre en un host con age instalado (HP One / fleet-1 / laptop).
# NO imprime valores ni la llave: la pública se deriva en runtime del
# archivo de llaves age, sin echo.
# Salida: ../cifrado/llaves-privado.tar.gz.age (eso sí puede ir a GitHub).
set -euo pipefail
DIR="$(cd "$(dirname "$0")/.." && pwd)"
AGE_KEY_FILE="${AGE_KEY_FILE:-$HOME/.config/sops/age/keys.txt}"
mkdir -p "$DIR/cifrado"
PUBKEY="$(grep -m1 'public key' "$AGE_KEY_FILE" | awk '{print $NF}')"
[ -n "$PUBKEY" ] || { echo "no se encontró la llave pública age" >&2; exit 1; }
tar -czf - -C "$DIR" privado | age -r "$PUBKEY" -o "$DIR/cifrado/llaves-privado.tar.gz.age"
ls -l "$DIR/cifrado/llaves-privado.tar.gz.age"
echo "OK: cifrado generado (sin valores en claro, solo el .age puede ir a GitHub)"
