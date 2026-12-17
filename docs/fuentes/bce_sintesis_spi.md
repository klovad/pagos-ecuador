# BCE: SPI y CCE en Síntesis (SAP BusinessObjects)

- **Páginas:** `contenido.bce.fin.ec/sistema-de-pagos-interbancarios-visualizadores/` y
  `/camara-de-compensacion-especializada-visualizadores/`. Cada enlace abre un documento de
  Web Intelligence en `sintesis.bce.fin.ec/AccesoBO/genericOpenDocument.jsp?tipo=Tab&idObjeto=<CUID>&sInstance=Last`
  con el usuario público del portal.
- **Acceso:** no hay descarga directa; el visor se dibuja con JavaScript. El visor público
  ofrece **Exportar → CSV → Datos**, que entrega el proveedor de datos completo (no las
  tablas del informe). Se automatiza con Playwright (`nucleo/sintesis.py`). Cada
  exportación tarda de 1 a 5 minutos.
- Muestras del 2026-12-16 en `data/raw/spi/2026-12-16/` y `data/raw/cce/2026-12-16/`. SPI Totales y Sectores Entidades Ordenantes se perfilaron y se descartaron (no se guardan).

| Documento | CUID | Proveedor | Filas | Tamaño |
|---|---|---|---|---|
| SPI Totales | `FoCbAVycKAMASi8AAECJkNBCABshh3hV` | SPI | 1.867.799 | 178 MB |
| SPI Público / Privado | `FkupAVw4jQkASi8AAEB5gtJCABshh3hV` | SPI | 3.874.314 | 945 MB |
| SPI Sectores Entidades Ordenantes | `FiUH.1vmkAYASi8AAECZotJCABshh3hV` | SPI | 3.864.880 | 584 MB |
| SPI Sectores Entidades Beneficiarias | `FpJjAVyGlQEASi8AAEDp8NBCABshh3hV` | SPI | 1.867.801 | 495 MB |
| CCE Totales | `Fsu8BlxwTgcASi8AAEAp49JCABshh3hV` | CCE | 321 (221 en el CSV) | 16 KB |
| SPI / PIB | `Fs8fEFzgWwYAtDoAAABXE.O5AFBWn8En` | no se exportó: el JSON del portal ya trae la razón | | |

Se cargan **SPI Público / Privado**, **SPI Sectores Entidades Beneficiarias** y **CCE
Totales** (decisión PG4).

## SPI Público / Privado (perfil)

UTF-8, separador coma, todo entre comillas. Columnas:

| Columna | Contenido |
|---|---|
| `Año`, `Mes Numerico`, `Nombre Mes` (con espacios a la derecha), `Mes` (`2026/Oct`) | Repiten la fecha |
| `ORDENADAS` | `LIQUIDADAS` o vacío |
| `Grupo Sector Entidad Ordenante` | BANCO CENTRAL DEL ECUADOR, SECTOR PRIVADO, SECTOR PÚBLICO |
| `Sector Entidad Ordenante` | BANCO CENTRAL DEL ECUADOR, BANCOS PRIVADOS, COOPERATIVAS DE AHORRO Y CRÉDITO, MUTUALISTAS, OTRAS, SEDPES, E. FIN. PÚBLICAS (cada uno con un solo grupo) |
| `Valor` | USD, coma decimal, sin separador de miles |
| `No. Registros` | Número de órdenes |
| `Codigo Ifi` + `Nombre Estado Final` | **Estado final de la orden**, no la entidad: 1 ACREDITADA y 20 motivos de rechazo (2 RECHAZADA CUENTA CERRADA, 3 RECHAZADA CUENTA NO EXISTE, 16 NUMERO DE CEDULA O RUC NO CORRESPONDE, …). El nombre trae espacios a la derecha hasta 100 caracteres |
| `Fecha` | `2026/11/13 00:00:00`, día hábil (lunes a viernes) |
| `Cta Cte Ben` | Cuenta corriente **en el BCE** de la entidad beneficiaria (7 u 8 dígitos; 594 distintas). Vacía en 6.135 filas |

- **Grano único:** fecha × sector ordenante × estado final × cuenta beneficiaria (0
  duplicados).
- `ORDENADAS = LIQUIDADAS` ⇔ `Codigo Ifi = 1` (ACREDITADA). El resto son órdenes no
  liquidadas, con su motivo.
- Desde 2002-08-28. Al exportar el 2026-12-16 llega al 2026-11-13: SPI Totales, exportado
  el mismo día, llega al 2026-11-04 (cada documento tiene su propia instancia programada).
- 5 filas con valor negativo (p. ej. −360,75 en una orden rechazada).
- **Conciliación con el PDF anual** (liquidadas): 2023 = 165.725,98 musd y 128,10 millones
  de operaciones; 2024 = 173.980,77 y 123,88. Coinciden al centavo con las Tablas 1 y 3
  del Documento estadístico 2024.

## SPI Sectores Entidades Ordenantes

Mismo grano que Público / Privado (0 duplicados en fecha × sector × estado × cuenta), sin
el grupo y con `Clasificación Sector Ordenante`: BANCOS PRIVADOS y OTRAS → SECTOR
FINANCIERO PRIVADO; COOPERATIVAS y MUTUALISTAS → SECTOR FINANCIERO POPULAR Y SOLIDARIO;
E. FIN. PÚBLICAS → SECTOR FINANCIERO PÚBLICO. La exportación del 2026-12-16 llegaba al
2026-11-04. No se carga: la clasificación ya viene del lado beneficiario.

## SPI Sectores Entidades Beneficiarias (perfil)

Columnas: `Año`, `ORDENADAS`, `Mes Numerico`, `Nombre Mes`, `Mes`, `Valor`, `Sector Entidad
Beneficiario`, `No. Registros`, `Clasificación Sector Beneficiario`, `Cta Cte Ben`,
`Codigo Ifi`, `Nombre Estado Final`, `Fecha`.

- Grano: fecha × sector beneficiario × estado × cuenta. Sin el sector, (fecha, estado,
  cuenta) tiene 2 duplicados: la cuenta vacía con dos sectores el mismo día.
- **El sector de una cuenta cambia en el tiempo:** la cuenta 1700319 es OTRAS hasta
  2017-07-20 y BANCOS PRIVADOS desde 2017-07-21. Por eso el sector va en el hecho, no en la
  cuenta.
- Los mismos 21 estados y los mismos 7 sectores; cada sector tiene una sola clasificación.

## CCE Totales (perfil)

Columnas: `Año`, `Año Mes` (`2026/Oct`), `Mes` (sin cero), `Mes Corto`, `Mes Completo`,
`Mes alfanumérico` (con cero), `Valor Monto Ordenado Bilateral`, `Valor Haber Multilateral`
(USD, coma decimal).

- 221 meses, 2008-07 a 2026-11, uno por fila. El diálogo declara 321 filas: los 100 meses
  con las dos medidas son dos filas en el proveedor y una en el CSV.
- `Valor Monto Ordenado Bilateral` vacío solo en 2008-07; `Valor Haber Multilateral` solo
  de 2008-07 a 2016-11.
- **No es pago directo:** bilateral 2024 = 19.689 musd; la ACH-TETR del Documento
  estadístico = 39.984.

## SPI Totales

Mismas columnas sin el sector ordenante ni `Nombre Estado Final`. Es la suma del anterior
por sector ordenante: no se carga (sería la misma cifra dos veces).

## Lo que no hay

- **Nada de personas:** ni ordenante ni beneficiario final, ni cédula, ni cuenta del
  cliente. Lo más fino es la cuenta de la entidad en el BCE.
- **Sin nombre ni RUC de la entidad:** la cuenta en el BCE no trae a qué entidad
  pertenece. No se infiere (G7).
