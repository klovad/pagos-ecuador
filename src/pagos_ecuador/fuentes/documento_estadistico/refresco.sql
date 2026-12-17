-- staging_pagos.sistema_pago_anual → pagos.fact_sistema_pago_anio. Por sistema y año gana
-- el documento más reciente.

INSERT INTO pagos.fact_sistema_pago_anio AS f
    (fecha_id, sistema_pago_id, monto_musd, operaciones_millones, grado_desarrollo_veces,
     documento_anio, fecha_publicacion, source_file)
SELECT DISTINCT ON (s.codigo_sistema, s.anio)
       d.fecha_id, sp.sistema_pago_id, s.monto_musd, s.operaciones_millones, s.grado_desarrollo_veces,
       s.documento_anio, s.fecha_publicacion, s.source_file
FROM staging_pagos.sistema_pago_anual s
JOIN pagos.dim_sistema_pago sp USING (codigo_sistema)
JOIN ref.dim_fecha d ON d.fecha = make_date(s.anio, 12, 31)
ORDER BY s.codigo_sistema, s.anio, s.documento_anio DESC
ON CONFLICT (fecha_id, sistema_pago_id) DO UPDATE
SET monto_musd = EXCLUDED.monto_musd, operaciones_millones = EXCLUDED.operaciones_millones,
    grado_desarrollo_veces = EXCLUDED.grado_desarrollo_veces, documento_anio = EXCLUDED.documento_anio,
    fecha_publicacion = EXCLUDED.fecha_publicacion, source_file = EXCLUDED.source_file, fecha_carga = now()
WHERE (f.monto_musd, f.operaciones_millones, f.grado_desarrollo_veces, f.documento_anio)
      IS DISTINCT FROM (EXCLUDED.monto_musd, EXCLUDED.operaciones_millones, EXCLUDED.grado_desarrollo_veces, EXCLUDED.documento_anio)
