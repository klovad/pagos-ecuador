# Calidad de datos

Cada regla es una consulta en `meta_pagos.regla_calidad` que devuelve las filas que fallan.
**ERROR** revierte la carga de la fuente (el esquema `pagos` queda como estaba); **WARN**
publica y registra (contrato §5, G8).

## Reglas mínimas del contrato

| Regla | Cómo se cumple |
|---|---|
| Encabezado esperado | Cada parser compara el encabezado exacto (CSV de Síntesis, columnas del JSON) o busca el título de la tabla (PDF) y falla si no coincide |
| Codificación sin U+FFFD | Los tres lectores fallan si un texto trae U+FFFD |
| Llaves resueltas | Catálogos cerrados (`IND_D1`, `ANU_D1`); sectores, estados y cuentas del SPI se toman literales; una cuenta vacía va a la fila `SIN_CUENTA_EN_FUENTE` (G12) |
| Grano único | Llaves primarias de staging y hechos; el parser del JSON y de la CCE falla con un periodo repetido |
| FK válidas | Llaves foráneas de los hechos; `*_F1`/`SPI_F2` verifican que todo staging llegó al hecho |
| Valores de dominio | `ORDENADAS` ∈ {LIQUIDADAS, vacío}, códigos de estado numéricos, cuentas numéricas, periodicidad y medida del JSON |
| Filas declaradas | El número de filas que declara Síntesis en el diálogo de exportación se compara con lo leído (descarga truncada) |

## Reglas implementadas

| Código | Regla | Severidad | Migración |
|---|---|---|---|
| `IND_D1` | Código de variable del JSON fuera del catálogo | ERROR | `03` |
| `IND_D2` | Nombre, medida o periodicidad del indicador cambió | ERROR | `03` |
| `IND_F1` | Periodo del JSON sin fecha en `ref.dim_fecha` | ERROR | `03` |
| `IND_M1` | Meses faltantes en una serie mensual del JSON | WARN | `03` |
| `IND_V1` | Monto mensual ≤ 0 | ERROR | `03` |
| `ANU_D1` | Sistema del PDF fuera de `dim_sistema_pago` | ERROR | `04` |
| `ANU_R1` | Un documento más nuevo revisa una cifra anual | WARN | `04` |
| `ANU_V1` | Valor u operaciones anuales ≤ 0 | ERROR | `04` |
| `SPI_D1` | Un código de estado cambia de nombre o de marca de liquidación | ERROR | `05` |
| `SPI_D2` | Un sector con dos grupos o dos clasificaciones | ERROR | `05` |
| `SPI_D3` | El lado beneficiario nombra distinto un estado | ERROR | `05` |
| `SPI_F1`, `SPI_F2` | Fila de staging que no llegó a su hecho | ERROR | `05` |
| `SPI_C1` | SPI liquidado del mes ≠ indicador mensual del portal, ±1 musd | WARN | `05` |
| `SPI_C2` | Lado ordenante ≠ lado beneficiario por día, estado y cuenta, en las fechas que ambos cubren | WARN | `05` |
| `CCE_F1` | Mes de la CCE que no llegó al hecho | ERROR | `06` |
| `CCE_M1` | Meses faltantes en la CCE | WARN | `06` |

## Conciliaciones hechas al perfilar (2026-12-16)

| Cifra | Síntesis | Documento estadístico 2024 |
|---|---|---|
| SPI 2023, liquidado | 165.725,98 musd · 128,10 M operaciones | 165.725,98 · 128,10 |
| SPI 2024, liquidado | 173.980,77 musd · 123,88 M operaciones | 173.980,77 · 123,88 |
