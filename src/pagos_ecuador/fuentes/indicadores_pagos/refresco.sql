-- staging_pagos.indicador_pagos → hechos mensual y anual. El catálogo de indicadores es
-- cerrado (sql/03): un código que no está no pasa y falla la regla IND_D1.

INSERT INTO pagos.fact_indicador_pagos_mes AS f
    (fecha_id, indicador_pagos_id, monto_musd, fecha_dato_fuente, fecha_publicacion, source_file)
SELECT d.fecha_id, i.indicador_pagos_id, s.valor, s.fecha_fuente, s.fecha_publicacion, s.source_file
FROM staging_pagos.indicador_pagos s
JOIN pagos.dim_indicador_pagos i ON i.codigo_variable = s.codigo_variable AND i.periodicidad = 'MENSUAL'
JOIN ref.dim_fecha d ON d.fecha = (s.periodo + interval '1 month - 1 day')::date
WHERE s.periodicidad = 'MENSUAL'
ON CONFLICT (fecha_id, indicador_pagos_id) DO UPDATE
SET monto_musd = EXCLUDED.monto_musd, fecha_dato_fuente = EXCLUDED.fecha_dato_fuente,
    fecha_publicacion = EXCLUDED.fecha_publicacion, source_file = EXCLUDED.source_file, fecha_carga = now()
WHERE (f.monto_musd, f.fecha_dato_fuente) IS DISTINCT FROM (EXCLUDED.monto_musd, EXCLUDED.fecha_dato_fuente);

INSERT INTO pagos.fact_indicador_pagos_anio AS f
    (fecha_id, indicador_pagos_id, valor_pct, fecha_publicacion, source_file)
SELECT d.fecha_id, i.indicador_pagos_id, s.valor, s.fecha_publicacion, s.source_file
FROM staging_pagos.indicador_pagos s
JOIN pagos.dim_indicador_pagos i ON i.codigo_variable = s.codigo_variable AND i.periodicidad = 'ANUAL'
JOIN ref.dim_fecha d ON d.fecha = make_date(extract(year FROM s.periodo)::int, 12, 31)
WHERE s.periodicidad = 'ANUAL'
ON CONFLICT (fecha_id, indicador_pagos_id) DO UPDATE
SET valor_pct = EXCLUDED.valor_pct, fecha_publicacion = EXCLUDED.fecha_publicacion,
    source_file = EXCLUDED.source_file, fecha_carga = now()
WHERE f.valor_pct IS DISTINCT FROM EXCLUDED.valor_pct
