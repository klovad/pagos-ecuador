# Sistemas de pago del Ecuador: datos abiertos

Reúne en Postgres los datos públicos de los sistemas de pago que administra el Banco Central
del Ecuador (BCE): cuánto dinero se transfiere entre entidades, cuántas órdenes se rechazan
y por qué.

Es parte del proyecto [Datos económicos del Ecuador](https://github.com/klovad/economia-ecuador-docs),
que explica cómo se conecta con los demás temas.

## Qué contiene

| Tema | Qué hay | Desde |
|---|---|---|
| SPI (transferencias interbancarias) | Órdenes por día, sector y estado, incluidos los motivos de rechazo | 2002 |
| Cámara de Compensación Especializada | Montos mensuales | 2008 |
| Otros sistemas (SCI, cheques, SPL, recaudación) | Montos mensuales y su relación con el PIB | 2010 |
| Pago directo (tiempo real) | Valor y número de operaciones por año | 2015 |

El dato más detallado es la cuenta de cada entidad en el BCE. **No hay datos de personas.**

La lista completa, con el origen de cada archivo, está en
[`docs/fuentes_datos.md`](docs/fuentes_datos.md).

La descarga completa del SPI pesa cerca de 1 GB. Para probar, empieza con la fuente
`indicadores_pagos`.

## Cómo funciona

1. **Descarga** el archivo oficial y lo guarda sin cambios en `data/raw/`.
2. **Limpia** los datos y los pasa a tablas internas. Lo que no se puede interpretar se
   aparta con su motivo; no se adivina.
3. **Revisa** con reglas de calidad: que los totales cuadren, que no falten periodos. Un
   error grave impide publicar.
4. **Publica** las tablas y vistas para consultar.

## Cómo usarlo

**Antes de empezar** necesitas [uv](https://docs.astral.sh/uv/) y la base compartida ya
creada, con las dimensiones comunes (`ref`). Los pasos y el orden están en la
[guía general](https://github.com/klovad/economia-ecuador-docs#3-cómo-ponerlo-en-marcha).

```powershell
# 1. Instalar
uv sync
uv run playwright install chromium    # navegador que usan las fuentes spi y cce

# 2. Configurar: copia el ejemplo y pon en .env la contraseña de tu base
copy .env.example .env

# 3. Crear las tablas
uv run pagos-ecuador migrate

# 4. Ver las fuentes disponibles
uv run pagos-ecuador fuentes

# 5. Descargar y cargar todo, o solo una fuente
uv run pagos-ecuador actualizar
uv run pagos-ecuador actualizar --fuentes indicadores_pagos
```

`actualizar` se puede repetir: solo carga lo nuevo.

**Primera consulta:**

```sql
SELECT * FROM pagos.vw_spi_mes ORDER BY 1 DESC LIMIT 12;
```

## Esquemas en la base

| Esquema | Para qué sirve |
|---|---|
| `pagos` | **Datos para consultar** |
| `ref` | Dimensiones compartidas: fechas, territorio, actividades, países |
| `staging_pagos` | Interno: datos limpios antes de publicar |
| `meta_pagos` | Interno: registro de cargas y resultados de calidad |

## Documentación

| Si quieres… | Lee |
|---|---|
| entender las tablas y cómo se relacionan | [`docs/architecture.md`](docs/architecture.md) |
| conocer cada archivo y sus particularidades | [`docs/fuentes/`](docs/fuentes/) |
| calcular los pagos sobre el PIB | [`docs/razon_pib.md`](docs/razon_pib.md) |
| ver las reglas de calidad | [`docs/calidad_datos.md`](docs/calidad_datos.md) |
| saber por qué se hizo así | [`docs/decisiones.md`](docs/decisiones.md) |
| ver lo hecho y lo que falta | [`docs/roadmap.md`](docs/roadmap.md) |

## Probar cambios

```powershell
uv run ruff check .
uv run ruff format --check .
uv run pytest -m "not integration"    # no necesita base ni internet
```
