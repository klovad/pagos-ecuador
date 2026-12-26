# BCE: Documento estadístico de infraestructuras de mercado financiero (PDF)

- **Archivo:** `contenido.bce.fin.ec/documentos/Administracion/snp-DEIMP2024.pdf` (64
  páginas, `Last-Modified` = fecha de publicación). No existen `snp-DEIMP2022.pdf`,
  `snp-DEIMP2023.pdf` ni `snp-DEIMP2025.pdf` (404 el 2026-12-16); los documentos
  anteriores tienen otros nombres (`snp-estadistica-N.pdf`) y otro contenido.
- Lo elabora la Subgerencia de Administración de Sistemas de Pago del BCE.
- Muestra en `data/raw/documento_estadistico/muestra/`.

## Qué se toma

Solo la **Tabla 9** (página 24): valor y número de operaciones de las **transferencias
electrónicas en tiempo real (TETR)**, es decir, **pago directo**. Es la única serie pública
de pago directo: el BCE no la publica mensual ni por entidad. Nota 16 del documento: los
datos son la liquidación bruta bilateral que la ACH-TETR (Banred) remite al BCE; se
compensan en Banred y se liquidan en el BCE (en la CCE).

| Año | Valor (USD millones) | Operaciones (millones) | Grado de desarrollo (veces el PIB) |
|---|---|---|---|
| 2015 | 741,30 | 2,56 | 0,01 |
| 2020 | 7.860,42 | 25,78 | 0,08 |
| 2024 | 39.983,76 | 169,38 | 0,32 |

La tabla trae además el PIB (dominio produccion) y dos tasas de crecimiento (se calculan): no se
guardan.

## Trampas

1. **El texto contradice la tabla:** el párrafo de la página 24 atribuye a 2019 el valor
   de 2020 (7.860,42) y a 2020 y 2021 el mismo valor (12.644,09). El parser lee solo las
   filas de la tabla, entre el título y la línea `Fuente:`, y exige años consecutivos.
2. **Formato numérico del BCE:** punto de miles y coma decimal.
3. Cifras con 2 decimales: el número de operaciones está en millones (169,38), no en
   unidades. Se guarda así (`operaciones_millones`), sin inventar precisión.

## Lo demás que trae el documento (no se carga)

- Tablas 1–4 y 7–8: SPI, SCI y SSP anuales por sector. Salen más finas de Síntesis
  (`docs/fuentes/bce_sintesis_spi.md`); la conciliación usa estas cifras (SPI 2023:
  165.725,98 musd y 128,10 millones de operaciones; 2024: 173.980,77 y 123,88).
- Tabla 5: matriz SPI sector ordenante × receptor, solo 2024.
- Redes de pago por entidad (gráficos 5 y 6): solo imágenes.

## Implementación

- Fuente `documento_estadistico`, migración `sql/04_sistema_pago_anual.sql`. Prueba
  `snp-DEIMP<AAAA>.pdf` desde 2024 hasta el año en curso; si varios documentos traen el
  mismo año gana el más reciente, y una revisión dispara `ANU_R1` (WARN).
- Hecho `pagos.fact_sistema_pago_anio`, sistema `ACH_TETR`.
