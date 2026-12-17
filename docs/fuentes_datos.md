# Fuentes de datos

Tabla mantenida desde `../economia-ecuador-docs/dominios/pagos.md`. Perfiles en
[`fuentes/`](fuentes/).

| Prio. | Fuente | Acceso | Contenido | Grano / desde | Estado |
|---|---|---|---|---|---|
| P1 | Indicadores del portal (`datos_pagos.json`) | Descarga directa | SPI, SCI, CCC, SPL y recaudación de servicios básicos en musd; SPI/PIB y SCI/PIB | Mensual desde 2010-01 | Cargada ([perfil](fuentes/bce_indicadores_pagos.md)) |
| P1 | SPI Público / Privado (Síntesis) | Playwright, exportar datos | Órdenes por sector ordenante, estado final y cuenta beneficiaria en el BCE | Diario desde 2002-08-28 | Cargada ([perfil](fuentes/bce_sintesis_spi.md)) |
| P1 | SPI Sectores Entidades Beneficiarias (Síntesis) | Ídem | Órdenes por sector beneficiario, estado final y cuenta | Diario desde 2002 | Cargada |
| P1 | Documento estadístico de infraestructuras de mercado financiero | PDF anual | Pago directo (ACH-TETR): valor y operaciones | Anual 2015–2024 | Cargada ([perfil](fuentes/bce_documento_estadistico.md)) |
| P1 | CCE Totales (Síntesis) | Playwright | Monto ordenado bilateral y haber multilateral | Mensual desde 2008-07 | Cargada |
| — | SPI Totales, SPI Sectores Entidades Ordenantes (Síntesis) | Playwright | Repiten las cifras de los dos documentos cargados | Diario | No se cargan (PG4) |
| P3 | Visualizadores de SCI, CCC y SPL (Síntesis) | Playwright | Mismo formato que el SPI | Mensual o diario | Pendiente ([roadmap](roadmap.md)) |
