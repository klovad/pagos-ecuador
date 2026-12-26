# Razón de los pagos al PIB

Valor liquidado en el año sobre el PIB nominal, para el SPI, el SCI y el pago directo
(`ACH_TETR`), con el PIB de `produccion` (G17). Es una **consulta documentada, no una vista**
(PG9): no se guarda nada en `pagos`.

- **Numerador:** SPI y SCI, suma de los 12 meses de `fact_indicador_pagos_mes`; pago
  directo, `fact_sistema_pago_anio`. Un año con menos de 12 meses no sale.
- **Denominador:** `produccion.vw_pib_anio` (`codigo = 'PIB'`, `nominal_musd`). Si el año no
  tiene todavía cifra anual (hoy 2025), la suma de sus cuatro trimestres de
  `produccion.vw_pib_trimestre`; `origen_pib` lo dice. Entre 2010 y 2024 ambas coinciden al
  redondear a 2 decimales.
- `razon_pct` es porcentaje: 140 = 1,4 veces el PIB. No es una participación en el PIB: los
  pagos incluyen transacciones intermedias y financieras, y por eso pasan de 100.
- No se suman los sistemas entre sí: habría que descartar antes que un mismo pago pase por
  más de uno.

```sql
WITH pib AS (
    -- El PIB anual manda; si el año aún no tiene cifra anual, la suma de sus 4 trimestres.
    SELECT anio,
           coalesce(a.nominal_musd, t.nominal_musd) AS pib_musd,
           CASE WHEN a.nominal_musd IS NOT NULL THEN 'ANUAL' ELSE 'SUMA_TRIMESTRES' END AS origen_pib
    FROM (SELECT anio, nominal_musd FROM produccion.vw_pib_anio WHERE codigo = 'PIB') a
    FULL JOIN (SELECT anio, sum(nominal_musd) AS nominal_musd
               FROM produccion.vw_pib_trimestre WHERE codigo = 'PIB'
               GROUP BY anio HAVING count(nominal_musd) = 4) t USING (anio)
),
monto AS (
    -- SPI y SCI: 12 meses del portal.
    SELECT f.anio, s.codigo_sistema, sum(x.monto_musd) AS monto_musd
    FROM pagos.fact_indicador_pagos_mes x
    JOIN ref.dim_fecha f USING (fecha_id)
    JOIN pagos.dim_indicador_pagos i USING (indicador_pagos_id)
    JOIN pagos.dim_sistema_pago s USING (sistema_pago_id)
    WHERE s.codigo_sistema IN ('SPI', 'SCI')
    GROUP BY 1, 2 HAVING count(*) = 12
    UNION ALL
    -- Pago directo: cifra anual del Documento estadístico.
    SELECT f.anio, s.codigo_sistema, x.monto_musd
    FROM pagos.fact_sistema_pago_anio x
    JOIN ref.dim_fecha f USING (fecha_id)
    JOIN pagos.dim_sistema_pago s USING (sistema_pago_id)
    WHERE s.codigo_sistema = 'ACH_TETR'
),
publicada AS (
    SELECT f.anio, s.codigo_sistema, x.valor_pct AS razon_bce_pct
    FROM pagos.fact_indicador_pagos_anio x
    JOIN ref.dim_fecha f USING (fecha_id)
    JOIN pagos.dim_indicador_pagos i USING (indicador_pagos_id)
    JOIN pagos.dim_sistema_pago s USING (sistema_pago_id)
    UNION ALL
    SELECT f.anio, s.codigo_sistema, 100 * x.grado_desarrollo_veces
    FROM pagos.fact_sistema_pago_anio x
    JOIN ref.dim_fecha f USING (fecha_id)
    JOIN pagos.dim_sistema_pago s USING (sistema_pago_id)
)
SELECT m.codigo_sistema, m.anio, m.monto_musd, p.pib_musd, p.origen_pib,
       100 * m.monto_musd / p.pib_musd AS razon_pct,
       b.razon_bce_pct,
       100 * m.monto_musd / p.pib_musd - b.razon_bce_pct AS diferencia_pp
FROM monto m
JOIN pib p USING (anio)
LEFT JOIN publicada b USING (anio, codigo_sistema)
ORDER BY 1, 2;
```

## Comparación con lo que publica el BCE (2026-12-25)

| Sistema | Años | Publicado | Diferencia máxima |
|---|---|---|---|
| SPI | 2010–2025 | Porcentaje, 10 decimales (JSON del portal) | 0,00005 puntos (2025) |
| SCI | 2010–2025 | Porcentaje, 10 decimales (JSON del portal) | 0,000003 puntos (2025) |
| Pago directo | 2015–2024 | Veces el PIB, 2 decimales (PDF 2024) | 0,49 puntos (2022) |

| Año | SPI propia | SPI BCE | SCI propia | SCI BCE | Pago directo propia | Pago directo BCE |
|---|---|---|---|---|---|---|
| 2022 | 134,6599 | 134,6599 | 9,8469 | 9,8469 | 17,49 | 17 |
| 2023 | 137,1986 | 137,1986 | 9,5088 | 9,5088 | 21,10 | 21 |
| 2024 (PIB provisional) | 140,5310 | 140,5310 | 10,5312 | 10,5312 | 32,30 | 32 |
| 2025 (PIB por trimestres) | 149,0837 | 149,0837 | 10,6870 | 10,6870 | — | — |

**Por qué difieren:**

1. **SPI y SCI, 2024 y 2025:** el PIB que se deduce de la razón publicada
   (monto / razón) es unos 0,03–0,04 musd mayor que el de `produccion` (2024: 123.802,40
   contra 123.802,37). La causa exacta no está publicada; el efecto aparece en el quinto
   decimal. De 2010 a 2022 no hay diferencia, y en 2023 es de una millonésima de punto.
2. **Pago directo, redondeo:** el BCE publica veces el PIB con 2 decimales, es decir, de
   punto en punto porcentual. Todas las diferencias caben en ese redondeo (menos de 0,5
   puntos). La razón propia da más detalle: 2015–2017 figuran como 0,01 y van de 0,76 % a
   1,09 %.
3. **Pago directo, revisión del PIB:** el PDF usa un PIB distinto al vigente en dos años:
   121.147,06 musd en 2023 y 124.676,07 en 2024, contra 120.792,80 y 123.802,37 en
   `produccion`. Con el PIB del PDF, 2024 sería 32,07 % en vez de 32,30 %; redondeadas, ambas
   dan 0,32. De 2015 a 2022 los dos PIB coinciden.

La razón propia cambia cuando `produccion` carga una revisión del PIB; la publicada queda en
`fact_indicador_pagos_anio` y `fact_sistema_pago_anio` tal como salió.
