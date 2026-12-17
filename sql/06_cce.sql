-- Cámara de Compensación Especializada (CCE), montos mensuales de Síntesis.
-- Perfil: docs/fuentes/bce_sintesis_spi.md (sección CCE).

CREATE TABLE IF NOT EXISTS staging_pagos.cce_mes (
    periodo                       DATE PRIMARY KEY,    -- 1.º del mes
    monto_ordenado_bilateral_usd  NUMERIC(20, 2),      -- NULL: la fuente no lo publica ese mes
    haber_multilateral_usd        NUMERIC(20, 2),      -- NULL: la fuente no lo publica ese mes
    fecha_publicacion             DATE NOT NULL,
    source_file                   TEXT NOT NULL,
    fecha_carga                   TIMESTAMPTZ NOT NULL DEFAULT now(),
    fecha_actualizacion           TIMESTAMPTZ NOT NULL DEFAULT now(),
    CHECK (monto_ordenado_bilateral_usd IS NOT NULL OR haber_multilateral_usd IS NOT NULL)
);

CREATE TABLE IF NOT EXISTS pagos.fact_cce_mes (
    fecha_id                      INT PRIMARY KEY REFERENCES ref.dim_fecha,
    monto_ordenado_bilateral_usd  NUMERIC(20, 2),
    haber_multilateral_usd        NUMERIC(20, 2),
    fecha_publicacion             DATE NOT NULL,
    source_file                   TEXT NOT NULL,
    fecha_carga                   TIMESTAMPTZ NOT NULL DEFAULT now()
);
COMMENT ON TABLE pagos.fact_cce_mes IS 'Montos mensuales de la Cámara de Compensación Especializada del BCE (CCE Totales en Síntesis), desde 2008-07. La CCE liquida pago directo y otros medios de pago distintos del cheque: NO es el monto de pago directo (ese está en fact_sistema_pago_anio, ACH_TETR).';
COMMENT ON COLUMN pagos.fact_cce_mes.fecha_id IS 'Último día del mes (AAAAMMDD).';
COMMENT ON COLUMN pagos.fact_cce_mes.monto_ordenado_bilateral_usd IS 'Valor Monto Ordenado Bilateral, USD. NULL en los meses que la fuente no lo publica (2008-07).';
COMMENT ON COLUMN pagos.fact_cce_mes.haber_multilateral_usd IS 'Valor Haber Multilateral, USD. La fuente lo publica de 2008-07 a 2016-11; NULL después.';
COMMENT ON COLUMN pagos.fact_cce_mes.fecha_publicacion IS 'Día en que se exportó de Síntesis.';
COMMENT ON COLUMN pagos.fact_cce_mes.source_file IS 'Archivo de origen en data/raw/.';

INSERT INTO meta_pagos.regla_calidad (codigo, descripcion, tabla, severidad, consulta) VALUES
('CCE_F1', 'Mes de la CCE en staging que no llegó a fact_cce_mes', 'pagos.fact_cce_mes', 'ERROR',
 $q$SELECT s.periodo FROM staging_pagos.cce_mes s
    LEFT JOIN ref.dim_fecha d ON d.fecha = (s.periodo + interval '1 month - 1 day')::date
    LEFT JOIN pagos.fact_cce_mes f ON f.fecha_id = d.fecha_id
    WHERE f.fecha_id IS NULL$q$),
('CCE_M1', 'Meses faltantes en la serie de la CCE', 'pagos.fact_cce_mes', 'WARN',
 $q$SELECT g.mes::date FROM (SELECT min(periodo) AS ini, max(periodo) AS fin FROM staging_pagos.cce_mes) r
    CROSS JOIN LATERAL generate_series(r.ini, r.fin, interval '1 month') AS g(mes)
    WHERE NOT EXISTS (SELECT 1 FROM staging_pagos.cce_mes s WHERE s.periodo = g.mes)$q$)
ON CONFLICT (codigo) DO NOTHING;
