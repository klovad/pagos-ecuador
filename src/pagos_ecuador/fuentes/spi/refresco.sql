-- staging_pagos.spi_ordenante_dia / spi_beneficiario_dia → dimensiones y los dos hechos del SPI.

INSERT INTO pagos.dim_estado_orden (codigo_estado, nombre_estado, liquidada)
SELECT DISTINCT ON (estado_codigo) estado_codigo, estado_nombre, ordenadas = 'LIQUIDADAS'
FROM (SELECT estado_codigo, estado_nombre, ordenadas FROM staging_pagos.spi_ordenante_dia
      UNION SELECT estado_codigo, estado_nombre, ordenadas FROM staging_pagos.spi_beneficiario_dia) s
ORDER BY estado_codigo, estado_nombre
ON CONFLICT (codigo_estado) DO NOTHING;

INSERT INTO pagos.dim_sector_participante (sector, grupo_sector, clasificacion)
SELECT sector, 'NO INFORMADO', 'NO INFORMADO'
FROM (SELECT sector_ordenante AS sector FROM staging_pagos.spi_ordenante_dia
      UNION SELECT sector_beneficiario FROM staging_pagos.spi_beneficiario_dia) s
ON CONFLICT (sector) DO NOTHING;

UPDATE pagos.dim_sector_participante d
SET grupo_sector = g.grupo
FROM (SELECT sector_ordenante AS sector, min(grupo_sector_ordenante) AS grupo
      FROM staging_pagos.spi_ordenante_dia GROUP BY 1) g
WHERE g.sector = d.sector AND d.grupo_sector IS DISTINCT FROM g.grupo;

UPDATE pagos.dim_sector_participante d
SET clasificacion = c.clasificacion
FROM (SELECT sector_beneficiario AS sector, min(clasificacion_sector_beneficiario) AS clasificacion
      FROM staging_pagos.spi_beneficiario_dia GROUP BY 1) c
WHERE c.sector = d.sector AND d.clasificacion IS DISTINCT FROM c.clasificacion;

INSERT INTO pagos.dim_cuenta_bce (numero_cuenta, estado_cuenta)
SELECT cuenta, CASE WHEN cuenta = '' THEN 'SIN_CUENTA_EN_FUENTE' ELSE 'INFORMADA' END
FROM (SELECT cuenta_bce_beneficiaria AS cuenta FROM staging_pagos.spi_ordenante_dia
      UNION SELECT cuenta_bce_beneficiaria FROM staging_pagos.spi_beneficiario_dia) s
ON CONFLICT (numero_cuenta) DO NOTHING;

INSERT INTO pagos.fact_spi_dia AS f
    (fecha_id, sector_ordenante_id, estado_orden_id, cuenta_beneficiaria_id, monto_usd,
     operaciones_n, fecha_publicacion, source_file)
SELECT d.fecha_id, sp.sector_participante_id, e.estado_orden_id, c.cuenta_bce_id, s.monto_usd,
       s.operaciones_n, s.fecha_publicacion, s.source_file
FROM staging_pagos.spi_ordenante_dia s
JOIN ref.dim_fecha d ON d.fecha = s.fecha
JOIN pagos.dim_sector_participante sp ON sp.sector = s.sector_ordenante
JOIN pagos.dim_estado_orden e ON e.codigo_estado = s.estado_codigo
JOIN pagos.dim_cuenta_bce c ON c.numero_cuenta = s.cuenta_bce_beneficiaria
ON CONFLICT (fecha_id, sector_ordenante_id, estado_orden_id, cuenta_beneficiaria_id) DO UPDATE
SET monto_usd = EXCLUDED.monto_usd, operaciones_n = EXCLUDED.operaciones_n,
    fecha_publicacion = EXCLUDED.fecha_publicacion, source_file = EXCLUDED.source_file, fecha_carga = now()
WHERE (f.monto_usd, f.operaciones_n) IS DISTINCT FROM (EXCLUDED.monto_usd, EXCLUDED.operaciones_n);

INSERT INTO pagos.fact_spi_beneficiario_dia AS f
    (fecha_id, sector_beneficiario_id, estado_orden_id, cuenta_beneficiaria_id, monto_usd,
     operaciones_n, fecha_publicacion, source_file)
SELECT d.fecha_id, sp.sector_participante_id, e.estado_orden_id, c.cuenta_bce_id, s.monto_usd,
       s.operaciones_n, s.fecha_publicacion, s.source_file
FROM staging_pagos.spi_beneficiario_dia s
JOIN ref.dim_fecha d ON d.fecha = s.fecha
JOIN pagos.dim_sector_participante sp ON sp.sector = s.sector_beneficiario
JOIN pagos.dim_estado_orden e ON e.codigo_estado = s.estado_codigo
JOIN pagos.dim_cuenta_bce c ON c.numero_cuenta = s.cuenta_bce_beneficiaria
ON CONFLICT (fecha_id, sector_beneficiario_id, estado_orden_id, cuenta_beneficiaria_id) DO UPDATE
SET monto_usd = EXCLUDED.monto_usd, operaciones_n = EXCLUDED.operaciones_n,
    fecha_publicacion = EXCLUDED.fecha_publicacion, source_file = EXCLUDED.source_file, fecha_carga = now()
WHERE (f.monto_usd, f.operaciones_n) IS DISTINCT FROM (EXCLUDED.monto_usd, EXCLUDED.operaciones_n)
