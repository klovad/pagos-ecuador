-- staging_pagos.cce_mes → pagos.fact_cce_mes.

INSERT INTO pagos.fact_cce_mes AS f
    (fecha_id, monto_ordenado_bilateral_usd, haber_multilateral_usd, fecha_publicacion, source_file)
SELECT d.fecha_id, s.monto_ordenado_bilateral_usd, s.haber_multilateral_usd, s.fecha_publicacion, s.source_file
FROM staging_pagos.cce_mes s
JOIN ref.dim_fecha d ON d.fecha = (s.periodo + interval '1 month - 1 day')::date
ON CONFLICT (fecha_id) DO UPDATE
SET monto_ordenado_bilateral_usd = EXCLUDED.monto_ordenado_bilateral_usd,
    haber_multilateral_usd = EXCLUDED.haber_multilateral_usd,
    fecha_publicacion = EXCLUDED.fecha_publicacion, source_file = EXCLUDED.source_file, fecha_carga = now()
WHERE (f.monto_ordenado_bilateral_usd, f.haber_multilateral_usd)
      IS DISTINCT FROM (EXCLUDED.monto_ordenado_bilateral_usd, EXCLUDED.haber_multilateral_usd)
