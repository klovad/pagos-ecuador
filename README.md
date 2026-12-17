# pagos-ecuador

Dominio **Pagos** del ecosistema de datos económicos públicos del Ecuador: los sistemas de
pago que liquida el Banco Central del Ecuador y el pago directo.

- **SPI** (Sistema de Pagos Interbancarios): órdenes por día hábil, sector de la entidad
  ordenante, estado final (acreditada o motivo de rechazo) y cuenta beneficiaria en el BCE,
  desde 2002. Exportado de Síntesis, el servidor de reportes del BCE.
- **Pago directo** (transferencias en tiempo real de la ACH-TETR de Banred): valor y número
  de operaciones anuales desde 2015, del Documento estadístico de infraestructuras de
  mercado financiero. Es la única serie pública: el BCE no lo publica mensual ni por
  entidad.
- **Indicadores del portal:** montos mensuales del SPI, SCI, cámara de cheques, SPL y
  recaudación de servicios básicos desde 2010, y la razón SPI/PIB y SCI/PIB.

Solo datos públicos: lo más fino es la cuenta de la entidad en el BCE, **nunca personas**.

Comparte la base Postgres del ecosistema (`benchmark_cartera_depositos`). Lo global
(contrato de integración, decisiones globales, arquitectura) está en
[`../economia-ecuador-docs/`](../economia-ecuador-docs/), y el alcance del dominio en
[`dominios/pagos.md`](../economia-ecuador-docs/dominios/pagos.md).

| Esquema | Capa | Quién lo ve |
|---|---|---|
| `meta_pagos` | control: migraciones, archivos, corridas, calidad | ETL |
| `staging_pagos` | datos tipados por fuente + cuarentena (`rechazo`) | ETL |
| `pagos` | esquema estrella (consumo) | `marts_lectura` |
| `ref` | dimensiones comunes (fecha); dueño: empresas-ecuador | `marts_lectura` |

## Uso

```powershell
uv sync
uv run playwright install chromium   # solo si no está instalado (lo usa la fuente spi)
uv run pagos-ecuador migrate
uv run pagos-ecuador actualizar                      # todas las fuentes
uv run pagos-ecuador actualizar --fuentes spi        # una fuente
uv run pagos-ecuador actualizar --sin-descarga       # recarga lo ya descargado
```

`.env` apunta a la base compartida con el rol del ETL (ver `.env.example`).

## Documentación

| Tema | Documento |
|---|---|
| Fuentes y perfiles | [`docs/fuentes_datos.md`](docs/fuentes_datos.md), [`docs/fuentes/`](docs/fuentes/) |
| Modelo y arquitectura | [`docs/architecture.md`](docs/architecture.md) |
| Decisiones del repo | [`docs/decisiones.md`](docs/decisiones.md) |
| Calidad | [`docs/calidad_datos.md`](docs/calidad_datos.md) |
| Pendientes | [`docs/roadmap.md`](docs/roadmap.md) |
