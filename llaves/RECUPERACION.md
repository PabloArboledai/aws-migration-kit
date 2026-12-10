# Recuperación paso a paso — cuando se pierde un puente o un acceso

Horas en MST (Ciudad Juárez). No parar lo vivo. No imprimir valores.

## A. Perdí el puente a un fleet (mesh no responde)

1. Anotar hora y error exacto (banner timeout / proxy EOF / `Operation not permitted`).
2. Reintentar 3 veces con 15 s entre intentos: `mesh ssh <nodo> whoami`.
3. Si falla, sonda de rutas: `bash ~/workspace/llaves/scripts/check-all-routes.sh`
   y anotar qué ruta sigue viva.
4. Salto por fleet-1 (si fleet-1 responde): `mesh ssh fleet-1` y desde ahí
   `ssh ec2-user@<IP-privada-del-nodo>` (las IPs privadas están en
   `ops/mesh/nodes.yaml`).
5. Si fleet-1 tampoco responde, esperar a la siguiente oleada buena y
   reintentar; no declarar el nodo caído, solo la ruta.
6. Al recuperar, anotar en `INVENTARIO.md` fecha/hora y qué ruta funcionó.

## B. Perdí el push a GitHub (egress directo muerto)

1. Verificar: `curl -m 8 https://api.github.com` (timeout esperado si está muerto).
2. Usar el puente: `bash ~/workspace/llaves/scripts/push-via-fleet1.sh`
   desde el repo a pushear. El script hace bundle → stdin mesh → fleet-1
   → push, y verifica con `ls-remote == HEAD`.
3. Si el bundle es grande (>512 KB) el script lo parte en trozos de 256 KB
   solo; no cambiar el tamaño a mano (los trozos de 1 MB se cortan a los ~45 s).
4. Si fleet-1 no responde en 60 s, reintentar y anotar hora; no declararlo
   muerto.

## C. Perdí una llave SSH

1. Identificar cuál, por el mapa de `INVENTARIO.md` (nunca por el valor).
2. Si es la Ed25519 de esta VM: generar par nuevo, autorizar la pública
   en cada nodo, actualizar `~/.ssh/config` si aplica.
3. Si es la del fleet: re-descargar desde la consola AWS o desde la
   bóveda cifrada (age/sops); reabsorber al inventario cifrado.
4. Borrar copias viejas regadas de esa llave fuera de su almacén canónico.

## D. Perdí el acceso a Drive (rclone 429 / 403)

1. 429 = throttle de Google, no es falta de acceso: parar subidas, esperar
   la ventana de escritor único, reintentar con probe de 10 MB.
2. 403 en S3 con rol instancia = falta de permiso del rol: usar el perfil
   `daniela-rclone`, nunca el rol.
3. Si el `.conf` se perdió: re-autorizar por OAuth en el host dueño y
   guardar el remoto en `~/.config/rclone/rclone.conf` (600).

## E. Perdí la bóveda (age/sops)

1. La llave age vive en cada servidor en `~/.config/sops/age/keys.txt`
   y en el repo privado de la llave. Recuperarla de ahí, nunca pedirla
   a Rubén.
2. Sin la llave age, `secrets.enc.yaml` no se abre: no intentar
   forzarla, recuperar la llave primero.

## F. Perdí el acceso a Lenovo Escritorio (copia de este folder)

1. Este folder también vive en `~/workspace/llaves/` y, cuando se
   publique el kit, en GitHub (solo mapa/scripts, sin valores).
2. Re-copiar por mesh: `mesh scp -r ~/workspace/llaves/ lenovo:C:/Users/Usuario/Desktop/llaves/`
   (o la ruta de Escritorio que corresponda en Lenovo).
3. Verificar con `mesh ssh lenovo "dir C:\Users\Usuario\Desktop\llaves"`.
