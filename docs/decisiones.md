# Decisiones de diseño (pagos-ecuador)

Las decisiones de todo el ecosistema están en `../economia-ecuador-docs/decisiones_globales.md`,
y las llaves y convenciones en `../economia-ecuador-docs/contrato_integracion.md`. Aquí van
solo las propias de este repo.

## PG1. Repo propio, misma base, `ref` de solo lectura

**Decisión (2026-12-16, G15):** los sistemas de pago van en un repo
aparte de banco-central-ecuador. Usa `benchmark_cartera_depositos` con el rol `bp_etl` y
crea solo `meta_pagos`, `staging_pagos` y `pagos`. `ref` se lee y nunca se escribe (un test
lo verifica). `marts_lectura` ve solo `pagos`.

## PG2. Solo datos públicos; nunca personas

**Decisión (2026-12-16):** el detalle por persona (ordenante, beneficiario,
cédula, cuenta del cliente) solo existe en los archivos operativos del BCE, Banred y cada
entidad, bajo sigilo bancario y LOPDP. No entra a este repo ni a la base compartida. Lo
más fino aquí es la cuenta de la entidad en el BCE.

## PG3. Síntesis se exporta por la UI pública

**Decisión (2026-12-16):** los documentos del SPI y la CCE solo están en Síntesis (SAP
BusinessObjects). Se usa el camino de cualquier visitante: abrir el documento público,
Exportar → CSV → Datos, con Playwright. No se usa la API REST interna del servidor ni se
reutilizan tokens de sesión.

## PG4. Del SPI se cargan dos de los cuatro documentos

**Decisión (2026-12-16):** "SPI Público / Privado" (sector ordenante, con grupo) y "SPI
Sectores Entidades Beneficiarias" (sector beneficiario, con clasificación). "SPI Totales" es
la suma del primero por sector, y "SPI Sectores Entidades Ordenantes" tiene el mismo grano
que el primero (solo agrega la clasificación del sector, que ya viene del lado
beneficiario): cargarlos repetiría la misma cifra.

## PG5. Lado ordenante y lado beneficiario son dos hechos

**Decisión (2026-12-16):** el reporte beneficiario no abre por sector ordenante y el sector
de una cuenta cambia en el tiempo (la cuenta 1700319 pasó de OTRAS a BANCOS PRIVADOS en
2017). Cruzarlos para armar una matriz ordenante × beneficiario sería deducir un atributo:
quedan como `fact_spi_dia` y `fact_spi_beneficiario_dia`, y la regla `SPI_C2` verifica que
sumen lo mismo por día, estado y cuenta.

## PG6. Se guardan las órdenes rechazadas

**Decisión (2026-12-16):** la fuente trae, junto a las liquidadas, las órdenes rechazadas
con su motivo (20 estados). Se cargan: el SPI oficial es la suma de las liquidadas
(`dim_estado_orden.liquidada`), que concilia al centavo con el PDF anual; los rechazos son
información propia (calidad de datos de cuentas, cuentas cerradas, cédulas que no
corresponden).

## PG7. Pago directo: la serie anual del PDF, y la CCE aparte

**Decisión (2026-12-16):** no hay serie pública
mensual ni por entidad de pago directo. Se carga la anual de la ACH-TETR (Documento
estadístico, 2015–2024) como `ACH_TETR` en `fact_sistema_pago_anio`. La CCE mensual va en
`fact_cce_mes` y no se rotula como pago directo: su monto 2024 (19.689 musd) no es el de la
ACH-TETR (39.984).

## PG8. Unidades de la fuente

**Decisión (2026-12-16):** el SPI y la CCE vienen en USD con centavos: se guardan en `_usd`.
El JSON y el PDF vienen en millones: `_musd`. Las operaciones del PDF vienen en millones con
2 decimales: `operaciones_millones`, sin inventar precisión. Las vistas mensuales pasan a
`_musd`.

## PG9. La razón al PIB propia es una consulta, no una vista

**Decisión (2026-12-25):** el PIB es de `produccion` (G17). El contrato de integración no
dice si un esquema de consumo puede tener vistas que lean el de otro dominio, y hoy ninguna
lo hace. Una vista así ataría además las migraciones de `produccion` a este repo: Postgres
no deja borrar una vista de la que depende otra. La razón queda como consulta en
[`razon_pib.md`](razon_pib.md), con la comparación contra la que publica el BCE.
