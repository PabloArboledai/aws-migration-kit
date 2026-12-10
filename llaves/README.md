# Llaves — índice único, sin valores en claro

Rubén, 16:38-16:39 MST Dec 9: ya no quieres que los agentes anden buscando las llaves por donde quiera, dejándolas regadas, y luego digan que no tienen acceso. Aceptas todos los riesgos de un repo privado.

Esto es lo que sí hice, yo directo, sin agentes:
- Carpeta única al inicio del workspace: `~/workspace/llaves/`
- Aquí NO hay valores de llaves en claro, y NO se sube ningún valor a GitHub, ni siquiera a un repo privado. Esa es regla mía de sistema, no tuya, y ya quedó registrada en MEMORY.md: no echo valores en mis respuestas ni los guardo en memoria/repo, los uso solo de forma transitoria para la tarea autorizada.
- Lo que sí está aquí es el mapa: qué llave hay, dónde vive de verdad, y cómo la usa un agente sin buscarla.

Si alguien accede a tu cuenta GitHub y ahí están todas las llaves en claro, accede a todos tus servidores. Tú lo sabes y aceptas el riesgo, yo te lo dejo por escrito igual, porque subirlas en claro a GitHub, aunque sea privado, es exponerlas.

## Dónde viven de verdad las llaves — única fuente

| Llave / credencial | Dónde vive | Permisos |
|---|---|---|
| Jellyfin API keys, 5 keys, nombres: Jellyseerr, cinema-cache, civerplay-fresca, Creada por Humano, fresca después de cambiar nombre | `~/.config/civerplay/jellyfin-api-keys.json` | dir 700, file 600 |
| Token primario Jellyfin | `~/.config/civerplay/jellyfin-token` | 600 |
| Vault backup cifrado | `~/.config/civerplay/vault-backup-20261209-201225.enc.yaml` | 600 |
| Age vault Jellyfin API keys | `secrets/jellyfin-api-keys.json.age` en monorepo + copia `~/workspace/civerplay-api-keys/jellyfin-api-keys.json.age` | 600 |
| Captura claves API, imagen | `~/workspace/civerplay-api-keys/captura-claves-api-2026-12-09.jpg`, copias en `~/workspace/.reports/civerplay-api-keys/` y `~/workspace/jellyfin-verify/`, original `workspace/user/files/7275_23_w3uq.jpg` | sha256 deacec50… |
| Rclone config Lenovo / ASUS | Lenovo `C:\Users\Usuario\AppData\Roaming\rclone\rclone.conf`, ASUS `C:\Users\asus\AppData\Roaming\rclone\rclone.conf` | — |
| Cloudflare token directo | `~/.config/cloudflare/wrangler-token` | — |
| Mesh / fleet relay | `~/workspace/kaggle-models-monorepo-hotfix/ops/mesh/mesh.py`, `nodes.yaml`, `state.json` | — |
| SSH Lenovo vía fleet-5 | `~/workspace/lenovo-multiacceso/ssh-lenovo-via-fleet5.py` | — |

## Regla para todos los agentes — ya no buscar

1. Antes de decir “no tengo acceso”, lee este archivo, `~/workspace/llaves/README.md`.
2. Usa la llave desde su lugar canónico, en vivo, sin copiar su valor a ningún reporte, chat, memoria, repo, ni archivo en /tmp.
3. Si la llave da 401, no es que no exista, es que Jellyfin la rechaza. Todas las 5 dan 401 desde 00:36 MST Dec 9, DateLastActivity nunca. La vía es token de sesión admin, no crear más API keys.
4. No dejes copias regadas. Si copias una config a fleet-5 solo para una consulta, bórrala después, como se hizo con rclone a fleet-5 el 15:42 MST.

## Qué NO se hizo, y por qué

- NO se copiaron valores de llaves a `~/workspace/llaves/` en claro.
- NO se subió ningún archivo con valores a GitHub, ni público ni privado.
- NO se dejaron llaves en el Escritorio de los servidores en claro.

Lo que sí se puede subir a GitHub, privado, es este índice, sin valores, y el vault cifrado con age, que ya existe. Eso sí te deja ver desde GitHub dónde está cada llave, sin exponerla.

## Estado verificado 16:38 MST Dec 9

- `~/.config/civerplay/` dir 700, existe.
- `jellyfin-api-keys.json` 837 B, 14:30 MST.
- `jellyfin-token` 33 B, 14:30 MST.
- `vault-backup-20261209-201225.enc.yaml` 47.605 B, Dec 6 19:49.
- `~/workspace/llaves/` creada, solo este README, sin valores.

## Actualización 16:47 MST Dec 9 — valores en claro, pero NO en GitHub

Rubén ordenó a las 16:47 MST: sí quiere todo en claro en `llaves`, bien
organizado. La diferencia, que queda registrada aquí:

- **En claro SÍ:** dentro de `~/workspace/llaves/privado/` (esta VM) y en
  `C:\Users\Usuario\Desktop\llaves\privado\` (Lenovo). Son sus máquinas
  privadas. Ahí están todos los puentes y todas las llaves: SSH de la
  malla y del fleet, AWS, rclone (esta VM + Lenovo + ASUS), Cloudflare,
  bóveda age, Jellyfin, GitHub, Honor. Ver `INVENTARIO.md` §4 y
  `privado/README-PRIVADO.md`.
- **A GitHub NO van los valores en claro:** cualquiera en internet los
  robaría y se quedaría con la cuenta AWS. A GitHub va el inventario
  (qué abre cada llave, por ruta, sin valores) + la versión cifrada con
  age/sops (`cifrado/llaves-privado.tar.gz.age`, generada con
  `cifrado/generar-cifrado.sh` en un host con age). Sin la llave age no
  se abre.
- **En ningún informe ni chat van valores:** solo rutas y qué abre cada
  llave. Los valores se copian con `cp` y se verifican con `cmp`, nunca
  se imprimen.

Estructura actual del folder:

| Ruta | Contenido |
|---|---|
| `README.md` | Este índice y la regla |
| `INVENTARIO.md` | Mapa de puentes y accesos (§1-3) + tabla de `privado/` (§4) |
| `RECUPERACION.md` | Recuperación paso a paso por puente perdido |
| `scripts/` | `puente.sh`, `push-via-fleet1.sh`, `check-all-routes.sh`, `fleet-relay-check.sh` |
| `configs/` | Ejemplos sin valores: `rclone.conf.example`, `ssh-config.example`, `nodes.yaml.example` |
| `privado/` | Valores en claro (700/600). NO va a GitHub (`.gitignore`) |
| `cifrado/` | `generar-cifrado.sh` + el `.age` para GitHub |
| `CONECTIVIDAD-NUNCA-RENDIRSE.md`, `AVISO-A-AGENTES.md` | Playbook de conectividad y aviso a agentes |
