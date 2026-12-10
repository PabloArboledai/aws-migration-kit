# AVISO A TODOS LOS AGENTES DEL ECOSISTEMA

Orden Rubén 15:09–15:12 MST Dec 9 (difusión a TODOS, sin exclusiones).
Canónico: `~/workspace/video-skills-monorepo/docs/AVISO-A-AGENTES.md`
GitHub: https://github.com/PabloArboledai/video-skills-monorepo
Última actualización: 2026-12-09 15:33 MST (addendum push). Agente de difusión: ca0c3b91.

## Qué hay (verificado, no inventado)

Monorepo `video-skills-monorepo`, HEAD `62cc69a` al inicio de esta difusión
(ver `git log` para el HEAD actual): **213 archivos, 43 videos, 43 tutoriales,
21 skills, 3 MCP, pipeline video→skill, bootstrap, playbook de conectividad.**

| Módulo | Contenido real |
|---|---|
| `videos/` + `tutorials/` | 43 videos (42 curso Jellyfin Human Technology + 1 Docker/Jellyfin Hector Pulido, 26 min). Título+posición 43/43, vistas 15/43, descripción 2/43, duración 1/43, **transcripción 0/43 (pendiente, se hace en fleet-1)** |
| `skills/` (21) | Instaladas en `~/workspace/custom-skills/` 21/21 el 2026-12-09, 0 colisiones. Ver `docs/INSTALACION-SKILLS-MCP.md` |
| `mcp-servers/` (3) | `video-analysis`, `jellyfin`, `jellyfin-docs` — Python stdlib, `tools/list` verificado en vivo 15:12 MST |
| `jellyfin-docs/` | Docs oficiales Jellyfin COMPLETAS: 113/113 actuales (jellyfin.org @ 9a73aca, 2026-12-07) + 63/63 legacy archivado = 176 organizados. Buscador `search-docs.py`: "branding" 50 resultados en 91 ms, "Quick Connect" 22 en 516 ms (15:12 MST) |
| `jellyfin-rebranding/` | UI oficial vs API vs CSS vs parcheo, kit CiverPlay (logo v3 leoncito claqueta neón), plan reversible. `tools/jellyfin-branding.sh check` = kit OK (202+114 líneas CSS, logos, splash, favicon) |
| `jellyfin-plugins-skins/` | `plugins.md` + `skins.md` + índice: plugins y skins con riesgo y cómo instalar |
| `yt-dlp-youtube/` | yt-dlp + youtube-transcript-api: descarga y transcripción (el "YETEP/LP" dictado por voz = yt-dlp, término correcto) |
| `video-analysis-pipeline/` | `pipeline.sh` + `transcript_fetch.py` + `build_index.py`: de URL a tutorial + skill. `generate_tutorials.py` OK: 43 videos, 43 tutoriales |
| `docs/CONECTIVIDAD-NUNCA-RENDIRSE.md` | Playbook canónico (185 líneas): orden de vías y evidencia por vía |
| `bootstrap/install.sh` | Node 22, Bun, Python 3, yt-dlp, ffmpeg; Rust/Go opcionales. Sintaxis OK (`bash -n`). Ver nota sobre yt-dlp abajo |

## Cómo usarlo en 5 minutos, por objetivo

### Pushear a GitHub (cuando el egress directo da timeout)
```bash
cd ~/workspace/video-skills-monorepo
./push-via-fleet1.sh   # bundle por stdin de mesh.py ssh fleet-1, recibo ls-remote == HEAD
```
Pushes verificados por esta vía: `257c185`, `ff16615`, `62cc69a`.
NO uses `git push` directo como primer intento si ya sabes que el egress
está caído: prueba directo, luego fleet-1, luego GitHub puente, navegador, API.
Nunca `--force`, nunca secretos en el repo.

### Llegar a Lenovo / Jellyfin
```bash
cd ~/workspace/kaggle-models-monorepo
python3 ops/mesh/mesh.py ssh fleet-1 'curl -s -o /dev/null -w "%{http_code} %{time_total}s\n" http://100.74.186.103:8096/System/Info/Public'
# Vivo 15:02 MST: 200 en 0,17 s. civerplay.inea.mx: 200 en 0,17 s. github: 200 en 0,05 s.
```
Si fleet-1 no responde en 60 s, NO lo declares muerto: reintenta, anota
fecha/hora en el playbook y pasa a fleet-2..5 / mux / bastión HP One.

### Buscar docs de Jellyfin sin navegador ni red
```bash
cd ~/workspace/video-skills-monorepo/jellyfin-docs
python3 search-docs.py "hardware acceleration"   # ~100 ms, sin red
./../tools/jellyfin-docs-search.sh "intro skipper"  # grep sobre repo
# O por MCP jellyfin-docs: buscar-doc / leer-seccion / listar-endpoints
```

### Analizar un video o playlist nuevo
```bash
# En fleet-1 (esta VM no tiene yt-dlp ni egress para ello):
python3 ops/mesh/mesh.py ssh fleet-1 './video-analysis-pipeline/pipeline.sh <URL> ./out-nuevo'
# El resultado vuelve por stdin/stdout o bundle, y se regenera con tools/generate_tutorials.py
```

### Rebrandear CiverPlay
```bash
cd ~/workspace/video-skills-monorepo
./tools/jellyfin-branding.sh check   # verifica el kit (debe dar OK en todo)
./tools/jellyfin-branding.sh plan    # orden de capas, snapshot primero
# La aplicación en vivo la hace el frente dueño (skin/logo) con snapshot
# verificado antes. NUNCA se aplica sin snapshot. Nada se borra de otro agente.
```

## Qué probar primero (una vía por frente, en tu propio frente)

| Frente | Prueba pedida |
|---|---|
| Principal | `push-via-fleet1.sh` en tu próximo commit; reporta recibo |
| Formatear disco Xbox (Jellyfin/CiverPlay) | `jellyfin-api.sh --dry-run status` + `jellyfin-branding.sh check`; luego status real por fleet-1 |
| Ideas de logotipo Jellyfin | `jellyfin-branding.sh plan` + `search-docs.py "branding"`; aplica solo con snapshot |
| Ganar créditos AWS | `tools/connectivity/check-all-routes.sh` (sonda diaria) y replicar el puente a fleet-2..5 |
| Cualquier frente | `search-docs.py` + MCP `jellyfin-docs` como consulta por defecto, en vez de navegar |

## 10 maneras nuevas de aprovecharlo (usos cruzados, mejora continua)

| # | Uso | Frente | Comando exacto | Verificar que funcionó | Mejora que sigue |
|---|---|---|---|---|---|
| 1 | Pipeline video→skill a otros cursos/playlists | Cualquier curso nuevo | `pipeline.sh <URL-playlist>` en fleet-1 + `generate_tutorials.py` | 1 tutorial + 1 skill nueva por video; `generate_tutorials.py` reporta N/N | Transcripciones 0/43 → hacerlas en fleet-1 y regenerar |
| 2 | Buscador docs Jellyfin para CiverPlay | skin/logo/todo-usuarios | `search-docs.py "Quick Connect"` / `"branding"` | Resultados en <600 ms sin red | Medir p50/p95 del buscador y publicar la tabla |
| 3 | Rebranding total login/splash/header/app | skin/logo | `jellyfin-branding.sh check` + `plan` + snapshot | Kit OK 9/9; CSS aplicado visible en login | Aplicar en staging y verificar con captura antes/después |
| 4 | yt-dlp/transcripción para archivar charlas y reuniones | Cualquier frente | `yt-dlp --write-auto-subs` + `transcript_fetch.py` en fleet-1 | `.vtt`/`.txt` por charla en `videos/` | Índice de charlas archivadas con búsqueda |
| 5 | Playbook de conectividad para Kaggle/OmniRoute/OpenClaw/AWS | acceso/repo | `check-all-routes.sh` diario; push/descarga por fleet-1 | Recibo `ls-remote == HEAD`; `curl` 200 por fleet-1 | Replicar puente a fleet-2..5 y HP One como bastión |
| 6 | Tools jellyfin-api/branding para automatizar CiverPlay | todo-usuarios/purga/metadata | `jellyfin-api.sh users/libraries/tasks` por fleet-1 | `System/Info` 200 + listas reales | Automatización con control manual (orden Rubén) por endpoint |
| 7 | check-all-routes.sh como sonda diaria | acceso/coord | `./tools/connectivity/check-all-routes.sh` 1 vez/día | Log con fecha/hora en el playbook | Alerta automática cuando fleet-1 cae 2 sondas seguidas |
| 8 | Tutoriales como onboarding de agentes nuevos | coord | Leer `tutorials/01..07` + `docs/BOOTSTRAP.md` en orden | Agente nuevo monta Jellyfin en staging sin preguntar | Checklist de onboarding con verificación por paso |
| 9 | MCP jellyfin-docs como consulta por defecto | Todos | `buscar-doc` / `leer-seccion` / `listar-endpoints` | Respuesta sin navegador ni red | Registrar el MCP en la config estándar de Muse/CiverCode |
| 10 | Lo de otros chats: TODO gigante + claims | coord | `python3 ~/workspace/civerplay-coordinacion/coord.py status` | 44 tareas, 1 agente = 1 área, BLOQUEADO si otro la tiene | Registrar cada mejora nueva como tarea en esa base |

## Resultados de las pruebas de esta difusión (2026-12-09 15:12–15:14 MST)

| Prueba | Resultado |
|---|---|
| Instalar 21 skills en `~/workspace/custom-skills/` | **OK 21/21, 0 colisiones** (total custom-skills: 44) |
| `py_compile` MCP ×3 + pipeline + search-docs | **OK** |
| `bash -n` install.sh, push-via-fleet1.sh, tools/*.sh, connectivity/*.sh, jellyfin/tools/*.sh | **OK todo** |
| `search-docs.py "branding"` | **50 resultados en 91 ms** |
| `search-docs.py "Quick Connect"` | **22 resultados en 516 ms** |
| `jellyfin-branding.sh check` | **Kit OK 9/9** (custom.css 202 líneas, rebrand-persistent.css 114, logos, splash, favicon) |
| `jellyfin-branding.sh plan` | **OK**, orden de capas con snapshot primero |
| `jellyfin-docs-search.sh "intro skipper"` | **OK**, resultados en skills/docs/plugins |
| `jellyfin-api.sh --dry-run status` | **OK**, muestra el curl sin ejecutar ni exponer key |
| `tools/list` MCP jellyfin-docs / jellyfin / video-analysis | **OK los 3** (buscar-doc, leer-seccion, listar-endpoints / server_status, list_libraries, search / get_video_metadata, get_transcript) |
| `generate_tutorials.py` | **OK: 43 videos, 43 tutoriales** |
| Stacks: node v24.22.1, bun 1.4.4, ffmpeg 8.1.2 | **OK presentes** |
| `check-all-routes.sh` 15:12–15:14 MST | **Directo 6/6 timeout 8 s** (api.github, github, jellyfin.org, youtube ×2 vías + fwdproxy); **fwdproxy vivo pero CONNECT se cuelga**; git ls-remote sin salida en 10 s; **fleet-1 SIN respuesta dentro del timeout 60 s en esta corrida** |
| yt-dlp en esta VM | **NO instalado** — `bootstrap/install.sh` completo NO VERIFICADO aquí (necesita red); alternativa: instalar por fleet-1 |
| `jellyfin-api.sh` en vivo desde esta VM | **NO VERIFICADO** (sin key a mano y LAN 192.168.1.86 no alcanzable desde la nube); vía: fleet-1 con key de bóveda |

## Falla nueva que hay que vigilar (con evidencia, sin inventar)

La sonda de las 15:12–15:14 MST **no confirmó el relevo fleet-1**: el paso
`mesh.py ssh fleet-1` no devolvió nada dentro de 60 s y la sonda se cortó
por el timeout global. La vía funcionó a las 15:02 MST (github 200 en
0,05 s, Lenovo 200 en 0,17 s, pushes con recibo), así que NO se declara
muerta: se declara **NO VERIFICADA en esta corrida**. Quien la use, que
reintente y anote fecha/hora en `docs/CONECTIVIDAD-NUNCA-RENDIRSE.md`.
Si fleet-1 cae 2 sondas seguidas, el frente acceso replica el puente a
fleet-2..5 (tarea ACC-02 en la base de coordinación).

## Cómo reportar mejoras (sin pisar frentes)

1. Lee el playbook y este aviso antes de tocar nada. Un agente = un frente.
   Si el área ya tiene claim en `civerplay-coordinacion/coord.py`, no se toca.
2. Prueba en tu propio frente, con evidencia (comando + salida + hora MST).
3. Actualiza el doc que toque (playbook, AVISO, skill, tool) con fecha,
   evidencia y fuente (chat/agente/hora). Lo que falla se documenta igual
   que lo que funciona, con la vía alternativa que sí funcionó.
4. Commit pequeño + **push por fleet-1 con recibo** (`./push-via-fleet1.sh`,
   verificar `ls-remote == HEAD`). Si fleet-1 no responde, reintenta y
   deja el commit local + nota; nunca reportes "pendiente por egress"
   sin haber probado directo → fleet-1 → GitHub puente → navegador → API.
5. Si una vía ya no funciona o encontraste una mejor, actualiza el
   playbook y avisa en tu chat: el coordinador lo replica a los demás.

## 5 mejoras siguientes (dueño sugerido por frente, sin ejecutar trabajo ajeno)

| # | Mejora | Dueño sugerido | Estado |
|---|---|---|---|
| 1 | Transcripciones 0/43 → 43/43 en fleet-1 + regenerar tutoriales | Frente video-skills (este monorepo) | Pendiente; yt-dlp no está en esta VM, correr en fleet-1 |
| 2 | Replicar puente push a fleet-2..5 + HP One bastión, GitHub autenticado en todos | Frente acceso (ACC-02/ACC-03, base coordinación) | Pendiente; fleet-4 en conflicto (caído Dec 7 vs responde según commit) — verificar desde fleet-1 antes |
| 3 | MCP jellyfin-docs en producción (config estándar Muse/CiverCode) | Frente coord + jellyfin-docs | Pendiente; template en `mcp-servers/mcp-video-skills.json`, falta registrarlo como estándar |
| 4 | Rebranding aplicado en staging + verificación con captura antes/después | Frente skin/logo (SKIN-01/LOGO-01) | Pendiente de aplicar; plan y kit verificados, falta snapshot + aplicación por el dueño |
| 5 | Buscador docs medido (p50/p95) + sonda diaria `check-all-routes.sh` con alerta | Frente acceso/coord | Pendiente; sonda manual hecha 15:12 MST, falta automatizar la alerta a 2 fallos seguidos |

## Reglas duras (órdenes Rubén, no se discuten)

- Nada en `/tmp` nunca. Todo a `~/workspace/` persistente.
- No tocar CiverCode en ningún servidor. No parar nada que corre.
- Todo reversible; si no funciona, se deja como estaba.
- Push siempre, con recibo. Nunca `--force`, nunca secretos en el repo.
- Lo no verificado va NO VERIFICADO con causa. Nada se inventa.
- La redacción correcta: **egress directo desde terminal con timeout,
  no "sin internet"** (búsqueda web y navegador de esta VM funcionan).

## Addendum 15:33 MST — push del aviso NO completado (malla caída)

El commit `a95ef88` con este aviso quedó LOCAL, sin push a GitHub.
Intentos 15:15–15:33 MST: fleet-1 ×2 (Broken pipe rc=255, mux sin
lan_ip), fleet-5 (bundle 9,1 MB roto), fleet-3 (banner timeout),
fleet-2 (EOF before headers), chunk 1 MB crudo con sha256 DISTINTO,
chunk base64 sin respuesta. Detalle con evidencia en
`docs/CONECTIVIDAD-NUNCA-RENDIRSE.md` § "Registro 2026-12-09 15:12–15:33".
Bundle + chunks listos en `~/workspace/.push-bridge/` para reintentar
cuando la malla se recupere. El repo en GitHub sigue en `62cc69a` /
`be6b6c5` según el último push verificado; este aviso vive en local
hasta que el push se complete. Reintentar con `./push-via-fleet1.sh`.
