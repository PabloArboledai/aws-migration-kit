# Supabase Danna — Inventario (solo nombres/rutas, NUNCA valores)

- Fecha: 2026-12-10 ~22:00 MST (coordinador frente Supabase Danna) · Actualizado 22:07 MST por trabajador de acceso al dashboard
- Cuenta: correo del dominio dannapaovega (login guardado en Secure Vault, ver abajo)
- Organización: "Supabase Danna", plan FREE
- Proyecto: en creación, nombre tipo "...'s Project", región Americas, Postgres default, Data API + RLS activados
- Estado del proyecto: CREACIÓN NO CONFIRMADA — falta el project ref / host de la base de datos. Sin ref no hay prueba de conexión posible (ver § Prueba de conexión).
- Contraseña de la base de datos: la ANTERIOR queda SUPERSEDED y NO se usa. La actual está absorbida en la Bóveda cifrada desde 2026-12-10 ~22:05 MST (entrada `supabase_danna`, clave `db_password` en `secrets/secrets.enc.yaml`); este inventario y ningún archivo, reporte ni memoria llevan el valor. Su hogar canónico es la Bóveda cifrada (ver § Hogar canónico).
- Investigación Supabase vs Snowflake: COMPLETADA 21:51 MST, informe `workspace/civerplay-inspeccion-drive/informe-supabase-vs-nube-2026-12-10.md`. Veredicto: catálogo completo (~5–8 GB) NO cabe en ningún free tier; maestro en Postgres local sobre el disco de 1 TB (Lenovo H:) y Supabase como fachada pública (API + Auth + Realtime) con subconjunto top ~100–200k (~100–200 MB). Supabase Free: 500 MB DB, pausa tras 7 días sin actividad, solo lectura al 95%. Plan de integración en 7 pasos SIN ejecutar (proyecto civerplay, esquema hot_movies + refs, sync nocturno, keep-alive semanal, pg_dump semanal).

## Inventario por nombre/ruta — qué abre cada credencial

| Llave / credencial | Qué abre | Dónde vive (ruta, nunca valor) | Estado 2026-12-10 |
|---|---|---|---|
| Login Supabase (usuario + contraseña de la cuenta) | Dashboard supabase.com, org "Supabase Danna" | Secure Vault, dominio supabase.com, id `5cc300ee-83a2-49ec-9b34-86d0142ed663`, disponible | 🟢 Guardado y disponible |
| `supabase:` (entrada VIEJA en sops) | Proyecto Supabase anterior (Discovery Hub, ref distinta) — NO es el proyecto Danna, no confundir | `secrets/secrets.enc.yaml` (monorepo canónico), claves `url` / `email` / `password` | 🟡 Preexistente, distinto proyecto |
| Project ref del proyecto Danna | Identifica el proyecto: host `db.<ref>.supabase.co`, URL `https://<ref>.supabase.co` | PENDIENTE — solo sale del dashboard (tarea de navegador del agente principal, en paralelo) | 🔴 Falta |
| API anon (public) key | Data API pública / cliente Supabase | PENDIENTE — dashboard → Project Settings → API | 🔴 Falta |
| API service_role key | Acceso total a la base (solo servidor, nunca en cliente) | PENDIENTE — dashboard → Project Settings → API | 🔴 Falta |
| JWT secret | Firma de tokens de Auth | PENDIENTE — dashboard → Project Settings → API | 🔴 Falta |
| Contraseña de la base de datos (actual) | Postgres del proyecto Danna (`postgres` @ `db.<ref>.supabase.co:5432`) | `secrets/secrets.enc.yaml` (monorepo canónico), entrada `supabase_danna`, clave `db_password` | 🟢 Guardado en Bóveda 2026-12-10 ~22:05 MST |
| Connection strings (directa + pooler) | Conexión Postgres directa y vía Supavisor | PENDIENTE — se derivan del ref + contraseña, sin escribirse en claro en ningún archivo | 🔴 Faltan |
| Supabase CLI / PAT (access token) | Gestión por CLI/API de Management | PENDIENTE — se genera en dashboard → Account → Access Tokens; CLI no instalado en esta VM (`supabase`, `psql` ausentes) | 🔴 Falta |
| Acceso al dashboard por malla (probado 22:07–22:11 MST) | Abrir supabase.com/dashboard desde la malla | Lenovo Chrome headless 🟢 llega a "Sign in | Supabase Dashboard" (sin sesión guardada); HP One Playwright Chromium 1255 🟢 llega a `/dashboard/org`; ASUS 🔴 sin ruta (proxy EOF, LAN sin ruta); Management API 🟠 sin PAT. Detalle: `workspace/civerplay-inspeccion-drive/informe-acceso-dashboard-supabase-2026-12-10.md` | 🟠 Bloqueado: la contraseña de la cuenta vive SOLO en Secure Vault (id `5cc300ee-…`, disponible, sin lectura para malla) — solo una tarea de navegador puede usarla |

## Hogar canónico de los secretos

- SOLO Bóveda cifrada viva (`secrets/secrets.enc.yaml` + bootstrap `ops/vault/bootstrap.sh`) y Secure Vault.
- NUNCA en texto plano en el repo, en `~/workspace/llaves/` (aquí solo este inventario, sin valores), en reportes ni en memoria.
- NUNCA en `~/workspace/llaves/privado/` para este frente (la tarea ordena Bóveda cifrada, no claro en llaves).
- El repo documenta DÓNDE vive cada credencial, no el valor.
- Bundle cifrado de respaldo: `~/workspace/llaves/cifrado/llaves-privado.tar.gz.age` (3.577.784 B, 10 dic 02:21 MST) — NO se regenera por este frente: no contiene secretos nuevos de Supabase Danna (este inventario no lleva valores).

## Réplica del inventario (este archivo, sin valores)

| Destino | Ruta | Estado |
|---|---|---|
| Esta VM | `~/workspace/llaves/supabase-danna-INVENTARIO.md` | 🟢 Este archivo |
| Repo (GitHub) | Inventario sin valores, versionable; valores nunca | 🟡 Pendiente de push por el agente principal (este coordinador no pushea) |
| Lenovo | `C:\Users\Usuario\Desktop\llaves\supabase-danna-INVENTARIO.md` | Verificado por `dir` tras copia por malla (ver informe final) |
| ThinkPad | `C:\Users\Usuario\Desktop\Llaves-Acceso-Servidores\supabase-danna-INVENTARIO.md` (ThinkPad NO tiene carpeta `llaves`; su folder de llaves es `Llaves-Acceso-Servidores`) | Verificado por `dir` tras copia por malla (ver informe final) |

## Prueba de conexión a la base de datos

- 🔴 BLOQUEADA — sin project ref / host no hay a qué conectar. Probar la contraseña actual contra el host del proyecto VIEJO (Discovery Hub) sería un falso negativo y está prohibido por el brief: la contraseña nueva es solo para el proyecto Danna.
- Tampoco se reintentó con la contraseña anterior (SUPERSEDED).
- Nota 22:11 MST (trabajador de acceso al dashboard): la contraseña DB ya está en sops (`supabase_danna.db_password`); el bloqueo es SOLO el ref/host. En cuanto el navegador entregue el ref, la prueba es inmediata con `psql`/driver y variable transitoria.
- Siguiente paso: el agente principal (navegador) confirma la creación del proyecto y entrega project ref + host (+ anon/service_role). Con eso, la prueba es: `psql` / driver Postgres con la contraseña actual solo por variable de entorno transitoria, `SELECT version();`, sin escribirla en archivo/log/reporte.

## Pendientes / siguiente paso (en orden)

1. Navegador (principal, en paralelo): confirmar proyecto creado; entregar project ref, host, anon key, service_role key, JWT secret.
2. ~~Absorber la contraseña actual de la base + las 3 claves API a `secrets/secrets.enc.yaml` (nueva entrada `supabase_danna`) por la vía sops establecida, sin pasar por archivos intermedios en claro.~~ 🟢 HECHO 2026-12-10 ~22:05 MST: contraseña DB actual absorbida como `supabase_danna.db_password` (verificación solo por nombres de claves; entrada vieja `unmapped.supabase` intacta; commit + push con recibo pendiente en este mismo frente). Quedan pendientes las 3 claves API (anon / service_role / JWT) cuando el navegador las entregue.
3. Con ref + host, probar la conexión Postgres (variable transitoria, `SELECT version();`) y registrar solo el resultado (éxito/fracaso + error verbatim sin la contraseña).
4. Instalar Supabase CLI / `psql` en esta VM solo cuando exista un PAT; generar el PAT en el dashboard.
5. Ejecutar el plan de integración de 7 pasos del informe 21:51 MST solo cuando el proyecto y las claves estén verificados (proyecto `civerplay`, esquema `hot_movies`, sync nocturno, keep-alive semanal).
