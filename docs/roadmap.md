# Hoja de ruta

## Hecho (2026-12-16)

- Esqueleto desde banco-central-ecuador; migraciones `01`–`06` aplicadas en la base
  compartida.
- Fuentes `indicadores_pagos`, `documento_estadistico`, `spi` y `cce` cargadas.

## Hecho (2026-12-25)

- Razón al PIB propia con el PIB de `produccion`, comparada con la del BCE
  ([`razon_pib.md`](razon_pib.md)).

## Pendiente

1. **Corrida programada:** `scripts/actualizar.ps1` y tarea semanal, como en
   banco-central-ecuador. La fuente `spi` necesita Chromium de Playwright en la máquina.
2. **SCI, CCC y SPL desde Síntesis:** mismos documentos que el SPI; hoy solo están los montos
   mensuales del JSON.
3. **Pago directo mensual o por entidad:** no es público. Si el BCE o Banred lo publican,
   va como fuente nueva en `fact_sistema_pago_*`.
4. **Entidad de cada cuenta en el BCE:** la fuente no lo dice. Si el BCE publica el catálogo
   de cuentas de los participantes, se agrega como atributo de `dim_cuenta_bce` y se cruza
   con bancos por RUC (`marts.dim_entidad`).
5. **Vista de la razón al PIB:** hoy es una consulta documentada (PG9). Pasa a vista si el
   contrato de integración llega a permitir vistas que lean el esquema de otro dominio.
