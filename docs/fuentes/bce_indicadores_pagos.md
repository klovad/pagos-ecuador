# BCE: indicadores de medios y sistemas de pago (`datos_pagos.json`)

- **Página:** `contenido.bce.fin.ec/estadisticas-del-sector-medios-y-sistemas-de-pagos/`,
  bloque "Principales Indicadores del Sector". Cada indicador es un HTML
  (`wp-content/uploads/ESTADISTICAS-ECONOMICAS/indicadores/SPI.html`, `SCI.html`, `CCC.html`,
  `SPL.html`, `MontoRecaudado.html`, `SPI_PIB.html`, `SCI_PIB.html`) que lee el mismo JSON.
- **Archivo:** `wp-content/uploads/ESTADISTICAS-ECONOMICAS/indicadores/datos_pagos.json`,
  descarga directa, `Last-Modified` = fecha de publicación (muestra: 2026-11-23).
- Muestra en `data/raw/indicadores_pagos/muestra/`.

## Formato (perfil del 2026-12-16)

- UTF-8 sin BOM, sin U+FFFD. Un objeto con la lista `view_ind_pagos`: **898 filas**.
- Columnas (todas sin nulos): `Indicador`, `Código Variable Dinámica`, `Fecha`, `Carga`,
  `Periodicidad` (`M`/`A`), `Valor` (número), `Medida`, `Segmento` (siempre
  `Indicadores Económicos`).

| Código | Indicador | Periodicidad | Medida | Desde – hasta | Filas |
|---|---|---|---|---|---|
| val_ind_0001 | Sistema de Pagos Interbancarios | M | Millones de USD | 2010-01 – 2026-10 | 202 |
| val_ind_0002 | Sistema de Pagos Interbancarios / PIB | A | Porcentaje | 2010 – 2025 | 16 |
| val_ind_0003 | Sistema de Cobros Interbancarios | M | Millones de USD | 2010-01 – 2026-10 | 202 |
| val_ind_0004 | Sistema de Cobros Interbancarios / PIB | A | Porcentaje | 2010 – 2025 | 16 |
| val_ind_0005 | Sistema de Pagos en Línea | M | Millones de USD | 2010-01 – 2026-10 | 202 |
| val_ind_0006 | Cámara de Compensación de Cheques | M | Millones de USD | 2010-01 – 2026-10 | 202 |
| val_ind_0007 | Monto Recaudado Servicios Básicos | M | Millones de USD | 2022-01 – 2026-10 | 58 |

## Trampas

1. **La `Fecha` mensual no es el día 1:** 873 filas el día 1, 15 el 2, 5 el 3 y 5 el 4
   (p. ej. `2026-08-03`, `2026-09-04`). Es la fecha de corte del BCE; el periodo es el
   mes. El parser falla si un mes aparece dos veces.
2. **`Carga` distinta por bloque:** mensuales `2026-11-23`, anuales `2026-05-14`.
3. **La razón al PIB es porcentaje:** 140,53 = 1,4 veces el PIB (el PDF anual la da en
   "veces": 1,40 para 2024). No hay número de operaciones en este JSON.
4. Sin meses faltantes en ninguna serie mensual.

## Implementación

- Fuente `indicadores_pagos`, migraciones `sql/02_sistema_pago.sql` y
  `sql/03_indicadores_pagos.sql`. Catálogo cerrado de indicadores (un código nuevo falla
  `IND_D1`).
- Hechos `pagos.fact_indicador_pagos_mes` (monto_musd) y `pagos.fact_indicador_pagos_anio`
  (valor_pct).
