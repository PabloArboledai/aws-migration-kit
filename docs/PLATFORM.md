# Plataforma / Servicio — diseño

## Visión

Cualquiera a quien le puedan borrar su AWS en cualquier momento entra a
la plataforma, conecta su cuenta AWS y su Google Drive, pulsa **"Migrar
mi cuenta completa"**, y el sistema hace automáticamente todo lo que
hicimos a mano el 2026-12-09: inventario, snapshots, empaque, subida
reanudable, verificación por hash, apagado y borrado uno por uno, y
restauración en una cuenta nueva. Gratis y open source para quien lo
autohospede; como servicio comercial gestionado para quien no quiera
operarlo.

## Usuarios

1. **Persona en pánico:** le van a cerrar la cuenta en horas/días. Quiere
   un botón, no un manual. Necesita progreso visible por recurso y la
   certeza de que nada se borra sin verificar.
2. **Operador / admin:** gestiona varias cuentas, quiere manifiestos,
   auditoría y restauración repetible.
3. **Desarrollador:** usa el kit como librería/CLI en sus propios
   runbooks y CI.

## Flujo de usuario (MVP)

```
1. Crear cuenta (email) -> 2. Conectar AWS (rol IAM de solo lectura +
   permisos de snapshot/export, nunca access keys en claro si se puede
   evitar; ver Seguridad) -> 3. Conectar Google Drive (OAuth, scope drive)
   -> 4. Inventario automático (solo lectura, tabla por recurso con tamaño)
   -> 5. Elegir destino y plan (qué se migra primero: sesiones, DBs, S3...)
   -> 6. Pulsar Migrar -> progreso en vivo por recurso (GiB, %, velocidad,
   ETA, verificado SÍ/NO) -> 7. Verificación automática + manifiesto
   -> 8. Congelar escrituras + re-verificar -> 9. Borrar uno por uno
   (con confirmación por recurso) -> 10. Restaurar en cuenta nueva
   (un clic, desde el manifiesto)
```

## Arquitectura de la plataforma

```
[Web UI / CLI] --HTTPS--> [API: FastAPI/Node]
                              |
        +---------------------+---------------------+
        |                     |                     |
   [Orquestador]        [Cola de trabajos]    [Manifiestos DB]
   (máquina de estados  (1 escritor a Drive    (Postgres: recurso,
    por recurso:          por cuenta destino;   estado, hash, tamaño,
    pendiente->copiando   backoff anti-429)     verificaciones)
    ->verificado->
    congelado->borrado)
        |
   [Workers] (uno por cuenta origen; corren EN la cuenta origen o en
   un nodo con egress limpio — nunca en el navegador del usuario)
        |-- AWS SDK (inventario, snapshots, export, RDS, DynamoDB)
        |-- rclone (S3/Drive, con probe + reintento)
        |-- tar/zstd (empaque)
        +-- age/sops (cifrado de credenciales)
```

- **El worker corre cerca del origen**, no en el navegador: la subida
  sale del propio servidor AWS (o de un nodo con IP limpia) directo a
  Drive, como en el rescate real. El navegador solo monitoriza.
- **Un solo escritor a Drive por cuenta destino** (cola con lock): es la
  lección más cara del rescate.
- **Manifiestos como fuente de verdad**: cada recurso tiene su manifiesto
  JSON (hash, tamaño, verificaciones). El borrado exige manifiesto
  verificado; la restauración solo lee manifiestos.
- **Reanudable por diseño**: cada pieza tiene estado; si el worker muere
  o la VM se reemplaza, el siguiente worker retoma desde el manifiesto,
  no desde cero.

## Seguridad de credenciales (lo más importante)

- **Nunca en claro**: ni en la base de datos, ni en logs, ni en el repo,
  ni en Drive de tercero. Cifrado en reposo con llave gestionada
  (KMS / age) y solo en memoria del worker durante el trabajo.
- **AWS por rol IAM, no por access key guardada**: el usuario crea un
  rol con los permisos mínimos (lista en `docs/RESTORE.md` §0) y
  confía en la plataforma por `AssumeRole` con `ExternalId` y
  expiración. Si insiste en access key, se cifra y se puede revocar
  desde la plataforma en un clic.
- **Drive por OAuth** con scope mínimo (`drive.file` si es posible) y
  token revocable; el usuario puede desconectar en cualquier momento.
- **Credenciales del servidor origen** (`.aws/`, `*.pem`, `.env`):
  excluidas de la copia en claro siempre; se rescatan cifradas con
  `age` a una llave que solo el usuario tiene, o no se rescatan.
- **Auditoría**: cada acción (copia, verificación, borrado) queda en
  log con quién, cuándo y qué hash. El borrado exige doble confirmación
  y manifiesto verificado.
- **Aislamiento**: un worker por cliente; nada de un cliente toca los
  datos de otro. Los datos en tránsito van por HTTPS/TLS; los tars en
  Drive pueden ir cifrados con `age` si el usuario lo pide.

## MVP (qué se construye primero)

1. CLI + orquestador local (este repo, ya existe) con manifiestos.
2. Inventario web de solo lectura + progreso en vivo (un dashboard).
3. Conectar AWS por rol + Drive por OAuth; migración de un recurso
   (S3) de punta a punta con verificación.
4. Resto de recursos (EBS, DynamoDB, RDS, Lambda/ECR/config).
5. Borrado uno por uno con guardas + restauración en cuenta nueva.
6. Multi-cuenta y colas.

## Modelo: gratis / open source y comercial

- **Open source (MIT)**: todo el kit, los scripts y el orquestador.
  Cualquiera lo autohospeda gratis y migra su cuenta.
- **Comercial gestionado**: la plataforma hospedada cobra por cuenta
  migrada o por TB (con un tier gratuito para rescates pequeños /
  emergencias). Lo que se cobra es la operación, el soporte y la
  monitorización — no el acceso al código.
- **Sin lock-in**: los manifiestos y los tars son del usuario, en SU
  Drive y con formatos estándar (tar+zstd, JSON, SQL). Si deja la
  plataforma, se lleva todo y puede restaurar a mano con este repo.

## Métricas de éxito

- Tiempo desde "conectar" hasta "primer recurso verificado en Drive".
- % de recursos verificados antes de cualquier borrado (objetivo: 100%).
- 0 borrados sin manifiesto verificado (objetivo: 0 excepciones).
- Restauración de prueba: cada manifiesto debe poder restaurarse en
  una cuenta de pruebas antes de declarar el rescate completo.
