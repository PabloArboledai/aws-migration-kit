# Arquitectura — aws-migration-kit

## Principio

Un rescate de cuenta AWS tiene tres planos separados, y mezclarlos es como
se pierde todo:

1. **Plano de blindaje (dentro de AWS):** snapshots EBS + AMIs + snapshots
   RDS. Rápido (minutos en lanzar, 1-2 h en completar), compra tiempo.
   **No es rescate**: si la cuenta muere, muere con ella.
2. **Plano de evacuación (fuera de AWS):** contenido en Drive (u otro
   almacenamiento externo), con verificación por hash. Es el rescate real.
3. **Plano de restauración (cuenta nueva):** todo vuelve a su lugar desde
   los manifiestos. Un respaldo que nunca se ha restaurado no es un
   respaldo, es una esperanza.

## Componentes

```
                         +------------------+
                         |  Cuenta AWS origen|
                         |  EC2 EBS S3 RDS  |
                         |  DynamoDB Lambda  |
                         |  ECR ECS SQS SNS  |
                         +----+----------+---+
                              |          |
              snapshots/AMIs  |          |  rclone / tar / dumps
              (plano 1)       |          |  (plano 2)
                              v          v
                    +----------------+  +------------------+
                    | AWS (snapshots)|  | Google Drive      |
                    |  (temporal)    |  | calamaro_andres   |
                    +----------------+  | + manifiestos    |
                                        |   JSON verificados|
                                        +--------+----------+
                                                 |
                                        restore  | (plano 3)
                                                 v
                                        +------------------+
                                        | Cuenta AWS nueva |
                                        | todo en su lugar |
                                        +------------------+
```

## Flujo por recurso

```
inventario (solo lectura)
  -> snapshot/AMI (blindaje)
  -> empaque (tars 2-5 GiB, sha256 por pieza) o copia directa (árboles chicos)
  -> probe 10 MB -> subida reanudable (un solo escritor)
  -> verificación MD5 + tamaño (rclone check)
  -> manifiesto JSON verificado
  -> congelar escrituras + re-verificar
  -> apagar -> borrar (uno por uno)
  -> restaurar en cuenta nueva desde manifiesto
```

## Decisiones de diseño (con su porqué)

| Decisión | Por qué (evidencia 2026-12-09) |
|---|---|
| Tars en vez de archivo por archivo | 280.591 archivos pequeños a 50/min = ~93 h; en tars, horas. El cuello es overhead de API, no ancho de banda. |
| Piezas de 1-3 GiB, no 6-28 GiB | Piezas grandes en una IP 429eada fallan 0/6; piezas de 1 GiB con probe pasan. |
| Un solo escritor a Drive | Dos uploaders paralelos = tormenta 429 y nadie avanza. |
| Uploader en la IP limpia, no en el nodo con más datos | El 429 es por IP de egreso, no por cuenta. fleet-4 429eaba en ambas cuentas; fleet-3 pasó al intento 1. |
| Staging por rsync VPC entre nodos | Los datos no pasan por locales ni por HP One saturado; la VPC entre fleets es rápida. |
| `rclone copy`, nunca `sync` | `sync` borra en destino; en un rescate eso es perder datos. |
| MD5 por archivo + `rclone check` por lote | Un copy rc=0 no es entrega. Triple evidencia: copy + check + tamaño. |
| Credenciales excluidas, cifrado aparte | Drive de tercero no es lugar para `.aws/credentials` ni `*.pem` en claro. |
| Manifiesto JSON como llave de borrado | Sin manifiesto verificado no hay borrado. El borrado es un acto administrativo, no un efecto secundario de la copia. |
| Scripts desacoplados con `nohup` | El runtime/VM se reinicia (07:12 MST vació /tmp y mató loops). Scripts en rutas durables, logs en rutas durables. |

## Límites conocidos

- **Drive: 750 GB/día por cuenta.** Un rescate de ~1,3 TB lleva 2+ días
  solo por este límite, aunque el ancho de banda dé más.
- **Google HTTP 429:** por IP y por exceso de escritores; se mitiga con
  escritor único, piezas pequeñas, probe y backoff. No se elimina.
- **RDS cifrado sin acceso KMS:** `accounts-db` quedó sin snapshot ni
  dump. Sin la llave no hay rescate de esa base: es un hueco que hay que
  declarar, no esconder.
- **Export de snapshot EBS a Drive:** bloqueado sin rol `vmimport` con
  permiso IAM. Sin él, el snapshot no sale de AWS en formato raw.
- **Archivos vivos (DBs en caliente):** la copia de archivos de una DB
  viva puede ser inconsistente. Para Postgres/MySQL el dump es la vía
  portable; la copia de archivos es complemento, no sustituto.
- **`/etc` tiene cientos de symlinks** que rclone salta; son enlaces
  recreables, no datos. El check reportará diferencias: esperado.

## Seguridad

- Credenciales AWS y de Drive: nunca en el repo, nunca en claro en
  Drive de tercero, nunca en logs. Van por variables de entorno,
  `AWS_PROFILE`, `rclone.conf` chmod 600 fuera del repo, y para el
  rescate cifrado, `age`/`sops` (ver `docs/PLATFORM.md` § Seguridad).
- El repo documenta DÓNDE vive cada credencial (ruta), nunca su valor.
- `rclone.conf` copiado entre nodos por scp: la copia temporal se
  destruye con `shred` tras usarla.
