# Arquitectura

Igual que el resto del ecosistema (`../economia-ecuador-docs/arquitectura_global.md`):
medallón en una sola base, SQL puro para `staging → consumo`, código por fuente.

```
contenido.bce.fin.ec (JSON, PDF)            sintesis.bce.fin.ec (Web Intelligence)
  → descarga directa                          → Playwright: Exportar → CSV → Datos
  → data/raw/<fuente>/<corte>/   (sha256 en meta_pagos.source_files)
  → parser por fuente: valida encabezado, códigos y fechas; tipa
  → staging_pagos.<tabla>   (COPY + CDC por columnas)
  → refresco.sql de la fuente → pagos.dim_* / fact_* / vw_*   (COMMENT ON en todo)
  → reglas de calidad (ERROR revierte la carga de la fuente)
```

## Código

| Ruta | Contenido |
|---|---|
| `src/pagos_ecuador/fuentes/<nombre>/` | Una carpeta por fuente con `descubrir`/`descargar`/`cargar` (G5) y su `refresco.sql` |
| `src/pagos_ecuador/nucleo/` | Lo propio de estas fuentes: exportación de Síntesis. Lo común (descargas, COPY + CDC, calidad, migraciones, orquestación) viene del paquete [`nucleo-ecuador`](https://github.com/klovad/nucleo-ecuador) |
| `sql/NN_*.sql` | Migraciones; registro en `meta_pagos.schema_migrations` |

## Fuentes

| Fuente | Origen | Corte en `data/raw/` | Tablas |
|---|---|---|---|
| `indicadores_pagos` | `datos_pagos.json` del portal | `<Last-Modified>` | `fact_indicador_pagos_mes`, `fact_indicador_pagos_anio` |
| `documento_estadistico` | `snp-DEIMP<AAAA>.pdf` | `<Last-Modified>` | `fact_sistema_pago_anio` (pago directo) |
| `spi` | Síntesis: SPI Público/Privado y SPI Sectores Entidades Beneficiarias (~1,4 GB) | día de la exportación | `fact_spi_dia`, `fact_spi_beneficiario_dia` |
| `cce` | Síntesis: CCE Totales | día de la exportación | `fact_cce_mes` |

## Modelo (esquema `pagos`)

```
dim_sistema_pago ──< dim_indicador_pagos ──< fact_indicador_pagos_mes / _anio
dim_sistema_pago ──< fact_sistema_pago_anio            (ACH_TETR = pago directo)

dim_sector_participante ─┐
dim_estado_orden ────────┼──< fact_spi_dia               (sector ordenante)
dim_cuenta_bce ──────────┘──< fact_spi_beneficiario_dia  (sector beneficiario)

fact_cce_mes
ref.dim_fecha en todos los hechos (fecha_id)
```

| Tabla | Grano | Filas (2026-12-16) |
|---|---|---|
| `fact_spi_dia` | día × sector ordenante × estado final × cuenta beneficiaria en el BCE | ~3,9 millones |
| `fact_spi_beneficiario_dia` | día × sector beneficiario × estado final × cuenta beneficiaria | ~1,9 millones |
| `fact_indicador_pagos_mes` | mes × indicador | 866 |
| `fact_indicador_pagos_anio` | año × indicador (razón al PIB) | 32 |
| `fact_sistema_pago_anio` | año × sistema | 10 |
| `fact_cce_mes` | mes | 221 |

Vistas: `vw_spi_mes` y `vw_spi_beneficiario_mes` (liquidado y rechazado por sector),
`vw_spi_rechazo_mes` (rechazos por motivo).

## Reglas de derivación documentadas (contrato §2b)

- **SPI oficial = órdenes liquidadas:** `dim_estado_orden.liquidada` sale de la columna
  `ORDENADAS = LIQUIDADAS` de la fuente. Concilia al centavo con el Documento estadístico.
- **Periodo de un dato mensual del JSON = el mes de su `Fecha`** (que cae entre el día 1 y
  el 4).
- **Sector de la entidad:** `grupo_sector` sale del lado ordenante y `clasificacion` del lado
  beneficiario; un sector que solo aparece de un lado queda `NO INFORMADO` en el atributo
  que falta.

## Tiempos

La fuente `spi` exporta ~1,4 GB de Síntesis (unos 10 minutos) y sube ~5,7 millones de filas
a staging con CDC. Se corre una vez por semana, como bancos.
