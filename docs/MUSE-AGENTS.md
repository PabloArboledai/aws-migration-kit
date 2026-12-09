# docs/MUSE-AGENTS.md — Instrucciones para agentes de Muse que usan este repo

> Lee este archivo ANTES de tocar nada. Si eres un agente de Muse
> trabajando en una migración con este kit, estas reglas están por encima
> de cualquier atajo que parezca más rápido.

## 0. La regla que lo cambia todo: tu máquina virtual se reemplaza

Tu VM **no es permanente**. Puede ser reemplazada en cualquier momento,
sin aviso. Cuando eso pasa:

- **`/tmp` se vacía.** El 2026-12-09 a las 07:12 un reinicio del runtime
  vació `/tmp`: murieron loops de subida, se perdieron scripts y logs
  (entre ellos el log de S3 v2 de HP One, cuyo estado final quedó
  **no verificable** para siempre). Nunca guardes nada que deba
  sobrevivir en `/tmp`.
- **Los procesos en tu VM mueren.** Un `rclone` corriendo en tu VM no
  sobrevive al reemplazo. El trabajo de subida vive en el servidor
  origen (fleet, HP One, Lenovo…), con `nohup` / `setsid`, no en tu VM.
- **Tu contexto se compacta.** No confíes en recordar: todo avance va
  a `PROGRESS.md`, `TODO.md` y `CHANGELOG.md` en el repo, con hora MST,
  agente ID, cifras medidas en vivo y archivo de informe.

**Consecuencias prácticas:**

1. Scripts y logs en rutas durables: `~/workspace/aws-migration-kit/`,
   `~/workspace/.reports/`, o el home del servidor origen. Nunca `/tmp`.
2. Todo proceso largo se lanza con `setsid nohup … &` y se verifica por
   `ps` + log, no por "lo lancé y no dio error".
3. Si tu VM se reemplaza a mitad de tarea: relee `PROGRESS.md` y
   `TODO.md`, verifica qué sigue vivo en los servidores (no en tu VM) y
   reanuda solo lo muerto. **Nunca reinicies lo vivo.**
4. Los secretos nunca van en archivos del repo ni en `/tmp`. Config
   rclone con `chmod 600`, fuera del repo, y copias temporales
   destruidas con `shred`.

## 1. Cómo usar este repo al máximo

1. **Lee primero:** `README.md` (reglas duras), `docs/LESSONS.md`
   (errores ya pagados), `PROGRESS.md` (estado vivo) y `TODO.md`
   (qué falta). Si no los leíste, no empieces.
2. **Lee `CHANGELOG.md` antes de reintentar algo.** Si un método ya se
   intentó y falló por una causa conocida, no lo repitas sin cambiar el
   método. Anota tu intento nuevo ahí.
3. **Repo primero, AWS después.** Todo script/comando va primero al repo
   (commit), luego push con recibo (`git ls-remote`), luego prueba en
   staging con una pieza chica, y solo entonces se corre en el servidor
   vivo. Nada pasa a producción sin pasar por GitHub.
4. **Un agente = un frente.** Un agente por servidor/recurso. No toques
   el frente de otro agente. Si otro agente ya corre una subida, no
   lances una segunda sobre el mismo destino.
5. **Un solo escritor a Drive por cuenta destino.** Dos uploaders
   paralelos a la misma cuenta = tormenta HTTP 429 y nadie avanza. La
   ventana de escritor único se anota (quién la tiene, desde cuándo) y
   se libera si el dueño se atora.
6. **Verifica antes de afirmar.** Solo cuenta como salvado lo verificado
   con MD5 / `rclone check` rc=0. "Subido" sin verificar NO es salvado.
   Mide en vivo (`rclone size`); nunca copies una cifra de otro informe
   sin re-medirla. Si dos cifras se contradicen, anota ambas y el método
   de cada una en `PROGRESS.md` → "Discrepancias abiertas".
7. **Solo `rclone copy`, nunca `sync`.** Un `sync` borra en destino.
8. **Nada se borra sin doble verificación** (hash + tamaño en destino, y
   manifiesto JSON verificado). Borrado uno por uno, nunca todos a la vez.
   El manifiesto JSON de `scripts/verify/` es la única llave del borrado.
9. **Credenciales nunca en claro a un Drive de tercero.** `.aws/`,
   `.ssh/*.pem`, `.env`, `*.key`, `rclone.conf` se excluyen siempre;
   van cifradas aparte con `age`/`sops` o no van.
10. **Probe de 10 MB antes de cada pieza.** Si el probe falla, se espera
    (backoff), no se insiste.
11. **Empaca antes de subir.** Archivo por archivo con miles de archivos
    pequeños = overhead de API de Drive (~50 arch/min; fleet-1: 280.591
    archivos = ~93 h). Empaca en tars zstd, piezas 2–5 GiB, con sha256
    por pieza y manifiesto. La pieza se reanuda sola si se corta.
12. **Nunca se para, reinicia ni pivota lo que ya corre.** El método
    nuevo se aplica solo a lo pendiente. Excepción: si seguir corriendo
    destruye datos, y se documenta por qué.
13. **No toques CiverCode.** Ninguna configuración de CiverCode en
    ningún servidor, nunca.
14. **Horas siempre en Ciudad Juárez (MST, UTC-7).** Los servidores y
    AWS loguean en UTC; convierte restando 7 h. Nunca cites una hora Z
    como si fuera Juárez.

## 2. Flujo de trabajo obligatorio por agente

```
1. Lee README + LESSONS + PROGRESS + TODO + CHANGELOG
2. Reclama tu frente (anota agente ID + tarea en TODO.md, estado "en curso")
3. Escribe el script en el repo (scripts/ o scripts/archive/ si es de un rescate real)
4. Commit + push con recibo (git ls-remote) — o anota por qué no se pudo
   (ej.: egress muerto; entonces el push queda pendiente y se dice así)
5. Prueba con una pieza chica en staging
6. Corre en el servidor origen con setsid nohup, desde ruta durable
7. Mide en vivo, verifica con MD5/check
8. Actualiza PROGRESS.md + TODO.md + CHANGELOG.md ANTES de cerrar
9. Informe final corto con: qué se hizo, cifras medidas, verificado SÍ/NO,
   qué falta, qué no se tocó
```

**Si cierras sin actualizar PROGRESS.md y TODO.md, el trabajo no está
terminado**, aunque la subida haya funcionado. El siguiente agente no
puede saber lo que hiciste si no está en el repo.

## 3. Cuando algo falla (checklist)

- **429 de Google:** no es por cuenta, suele ser por IP de egreso.
  Cambia de IP / servidor origen, baja a piezas de 1–2 GiB, probe antes
  de cada pieza, pausa entre piezas. No insistas desde la misma IP.
- **Proceso atorado (0 GiB/h, 0 CPU):** no lo mates a ciegas. Verifica
  log + `ps` + probe. Si retiene la ventana de escritor único, libérala
  o arregla su causa (ej.: `permission denied` en el config rclone).
- **Discrepancia de cifras:** re-mide en vivo con `rclone size`.
  Anota ambas cifras y el método. Valen las medidas en vivo.
- **VM reemplazada:** relee PROGRESS/TODO, verifica qué sigue vivo en
  los servidores, reanuda solo lo muerto desde script durable.
- **Mesh / SSH caído:** no es evidencia de que el nodo esté caído.
  Verifica por otra ruta (bastión, panel, ping) antes de afirmar nada.
- **C: / disco al 0%:** no borres a ciegas. Sube y verifica primero,
  borra solo lo verificado, y solo caché/temporal. Lo vivo no se toca.

## 4. Qué NO hacer nunca (pagado el 2026-12-09)

- No subir archivo por archivo 280.591 archivos pequeños.
- No lanzar dos uploaders al mismo Drive a la vez.
- No guardar scripts/logs en `/tmp`.
- No afirmar "verificado" sin MD5/check.
- No copiar cifras de otro informe sin re-medirlas.
- No borrar sin manifiesto JSON verificado.
- No subir credenciales en claro a Drive de tercero.
- No usar `rclone sync`.
- No parar/reiniciar lo que ya corre para "probar otro método".
- No encender un servidor parado sin orden explícita.
- No publicar el repo con secretos (escanea antes del commit).

## 5. Plantilla de informe final (corta, con evidencia)

```markdown
# <Tarea> — <fecha> <hora> MST
Agente: <id>
- Hecho: …
- Medido en vivo: <GiB subido / total, %, velocidad, ETA>
- Verificado: SÍ/NO (MD5/check, hash o rc)
- No tocado: …
- Falta: …
- Informe: <ruta en ~/workspace/.reports/>
```
