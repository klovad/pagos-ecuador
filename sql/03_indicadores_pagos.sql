-- Indicadores de sistemas de pago del portal del BCE (datos_pagos.json).
-- Perfil: docs/fuentes/bce_indicadores_pagos.md.

CREATE TABLE IF NOT EXISTS staging_pagos.indicador_pagos (
    codigo_variable      TEXT NOT NULL,
    periodicidad         TEXT NOT NULL CHECK (periodicidad IN ('MENSUAL', 'ANUAL')),
    periodo              DATE NOT NULL,          -- 1.º del mes o 1-ene
    indicador            TEXT NOT NULL,
    segmento             TEXT NOT NULL,
    fecha_fuente         DATE NOT NULL,          -- `Fecha` tal como viene (día 1 a 4 del mes)
    medida               TEXT NOT NULL CHECK (medida IN ('Millones de USD', 'Porcentaje')),
    valor                NUMERIC(24, 10) NOT NULL,
    fecha_carga_fuente   DATE NOT NULL,          -- `Carga` del JSON
    fecha_publicacion    DATE NOT NULL,          -- Last-Modified del archivo
    source_file          TEXT NOT NULL,
    fecha_carga          TIMESTAMPTZ NOT NULL DEFAULT now(),
    fecha_actualizacion  TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (codigo_variable, periodicidad, periodo)
);

CREATE TABLE IF NOT EXISTS pagos.dim_indicador_pagos (
    indicador_pagos_id  SERIAL PRIMARY KEY,
    codigo_variable     TEXT NOT NULL UNIQUE,
    indicador           TEXT NOT NULL,
    medida              TEXT NOT NULL,
    periodicidad        TEXT NOT NULL CHECK (periodicidad IN ('MENSUAL', 'ANUAL')),
    sistema_pago_id     INT NOT NULL REFERENCES pagos.dim_sistema_pago
);
COMMENT ON TABLE pagos.dim_indicador_pagos IS 'Indicadores del portal de estadísticas de medios y sistemas de pago del BCE (datos_pagos.json). Una fila por indicador.';
COMMENT ON COLUMN pagos.dim_indicador_pagos.indicador_pagos_id IS 'Llave sustituta.';
COMMENT ON COLUMN pagos.dim_indicador_pagos.codigo_variable IS 'Código Variable Dinámica del BCE (val_ind_0001 ...).';
COMMENT ON COLUMN pagos.dim_indicador_pagos.indicador IS 'Nombre del indicador tal como lo publica el BCE.';
COMMENT ON COLUMN pagos.dim_indicador_pagos.medida IS 'Unidad que declara la fuente: Millones de USD o Porcentaje.';
COMMENT ON COLUMN pagos.dim_indicador_pagos.periodicidad IS 'MENSUAL o ANUAL.';
COMMENT ON COLUMN pagos.dim_indicador_pagos.sistema_pago_id IS 'Sistema que mide (dim_sistema_pago). Asignado en este catálogo por el código de variable; el nombre del indicador lo repite.';

-- Catálogo cerrado: un indicador nuevo en el JSON falla IND_D1 y se agrega aquí con una
-- migración nueva. Los nombres son los literales de la fuente.
INSERT INTO pagos.dim_indicador_pagos (codigo_variable, indicador, medida, periodicidad, sistema_pago_id)
SELECT v.codigo_variable, v.indicador, v.medida, v.periodicidad, s.sistema_pago_id
FROM (VALUES
    ('val_ind_0001', 'Sistema de Pagos Interbancarios', 'Millones de USD', 'MENSUAL', 'SPI'),
    ('val_ind_0002', 'Sistema de Pagos Interbancarios / PIB', 'Porcentaje', 'ANUAL', 'SPI'),
    ('val_ind_0003', 'Sistema de Cobros Interbancarios', 'Millones de USD', 'MENSUAL', 'SCI'),
    ('val_ind_0004', 'Sistema de Cobros Interbancarios / PIB', 'Porcentaje', 'ANUAL', 'SCI'),
    ('val_ind_0005', 'Sistema de Pagos en Línea', 'Millones de USD', 'MENSUAL', 'SPL'),
    ('val_ind_0006', 'Cámara de Compensación de Cheques', 'Millones de USD', 'MENSUAL', 'CCC'),
    ('val_ind_0007', 'Monto Recaudado Servicios Básicos', 'Millones de USD', 'MENSUAL', 'RRP')
) AS v (codigo_variable, indicador, medida, periodicidad, codigo_sistema)
JOIN pagos.dim_sistema_pago s USING (codigo_sistema)
ON CONFLICT (codigo_variable) DO NOTHING;

CREATE TABLE IF NOT EXISTS pagos.fact_indicador_pagos_mes (
    fecha_id            INT NOT NULL REFERENCES ref.dim_fecha,
    indicador_pagos_id  INT NOT NULL REFERENCES pagos.dim_indicador_pagos,
    monto_musd          NUMERIC(20, 6) NOT NULL,
    fecha_dato_fuente   DATE NOT NULL,
    fecha_publicacion   DATE NOT NULL,
    source_file         TEXT NOT NULL,
    fecha_carga         TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (fecha_id, indicador_pagos_id)
);
COMMENT ON TABLE pagos.fact_indicador_pagos_mes IS 'Valor mensual liquidado por cada sistema de pago, según el portal del BCE. Desde 2010-01 (recaudación de servicios básicos desde 2022-01). Último valor publicado.';
COMMENT ON COLUMN pagos.fact_indicador_pagos_mes.fecha_id IS 'Último día del mes (AAAAMMDD).';
COMMENT ON COLUMN pagos.fact_indicador_pagos_mes.indicador_pagos_id IS 'Indicador (dim_indicador_pagos).';
COMMENT ON COLUMN pagos.fact_indicador_pagos_mes.monto_musd IS 'Monto del mes en millones de USD.';
COMMENT ON COLUMN pagos.fact_indicador_pagos_mes.fecha_dato_fuente IS 'Fecha que trae la fuente para el mes (día 1 a 4); se guarda para trazar, el periodo es el mes.';
COMMENT ON COLUMN pagos.fact_indicador_pagos_mes.fecha_publicacion IS 'Last-Modified del JSON en el servidor del BCE.';
COMMENT ON COLUMN pagos.fact_indicador_pagos_mes.source_file IS 'Archivo de origen en data/raw/.';

CREATE TABLE IF NOT EXISTS pagos.fact_indicador_pagos_anio (
    fecha_id            INT NOT NULL REFERENCES ref.dim_fecha,
    indicador_pagos_id  INT NOT NULL REFERENCES pagos.dim_indicador_pagos,
    valor_pct           NUMERIC(20, 10) NOT NULL,
    fecha_publicacion   DATE NOT NULL,
    source_file         TEXT NOT NULL,
    fecha_carga         TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (fecha_id, indicador_pagos_id)
);
COMMENT ON TABLE pagos.fact_indicador_pagos_anio IS 'Razón anual valor liquidado / PIB que publica el BCE para el SPI y el SCI (2010-2025). Se guarda tal como se publica; no se recalcula con un PIB de otro dominio.';
COMMENT ON COLUMN pagos.fact_indicador_pagos_anio.fecha_id IS '31 de diciembre del año (AAAAMMDD).';
COMMENT ON COLUMN pagos.fact_indicador_pagos_anio.indicador_pagos_id IS 'Indicador (dim_indicador_pagos).';
COMMENT ON COLUMN pagos.fact_indicador_pagos_anio.valor_pct IS 'Valor liquidado en el año como porcentaje del PIB (140 = 1,4 veces el PIB).';
COMMENT ON COLUMN pagos.fact_indicador_pagos_anio.fecha_publicacion IS 'Last-Modified del JSON en el servidor del BCE.';
COMMENT ON COLUMN pagos.fact_indicador_pagos_anio.source_file IS 'Archivo de origen en data/raw/.';

INSERT INTO meta_pagos.regla_calidad (codigo, descripcion, tabla, severidad, consulta) VALUES
('IND_D1', 'Indicador de pagos con código de variable fuera del catálogo (sql/03)', 'staging_pagos.indicador_pagos', 'ERROR',
 $q$SELECT DISTINCT s.codigo_variable, s.indicador FROM staging_pagos.indicador_pagos s
    LEFT JOIN pagos.dim_indicador_pagos d USING (codigo_variable) WHERE d.codigo_variable IS NULL$q$),
('IND_D2', 'El nombre del indicador cambió respecto del catálogo', 'pagos.dim_indicador_pagos', 'ERROR',
 $q$SELECT DISTINCT s.codigo_variable, s.indicador AS en_fuente, d.indicador AS en_catalogo
    FROM staging_pagos.indicador_pagos s JOIN pagos.dim_indicador_pagos d USING (codigo_variable)
    WHERE s.indicador <> d.indicador OR s.medida <> d.medida OR s.periodicidad <> d.periodicidad$q$),
('IND_F1', 'Todo periodo del staging llega al hecho (fecha en ref.dim_fecha)', 'pagos.fact_indicador_pagos_mes', 'ERROR',
 $q$SELECT s.codigo_variable, s.periodo FROM staging_pagos.indicador_pagos s
    JOIN pagos.dim_indicador_pagos d USING (codigo_variable)
    LEFT JOIN ref.dim_fecha f ON f.fecha = (CASE s.periodicidad WHEN 'MENSUAL'
         THEN (s.periodo + interval '1 month - 1 day') ELSE make_date(extract(year FROM s.periodo)::int, 12, 31) END)::date
    WHERE f.fecha_id IS NULL$q$),
('IND_M1', 'Meses faltantes en una serie mensual de indicadores', 'pagos.fact_indicador_pagos_mes', 'WARN',
 $q$SELECT d.codigo_variable, g.mes::date FROM pagos.dim_indicador_pagos d
    JOIN LATERAL (SELECT min(f.fecha) AS ini, max(f.fecha) AS fin FROM pagos.fact_indicador_pagos_mes x
                  JOIN ref.dim_fecha f USING (fecha_id) WHERE x.indicador_pagos_id = d.indicador_pagos_id) r ON true
    CROSS JOIN LATERAL generate_series(date_trunc('month', r.ini), r.fin, interval '1 month') AS g(mes)
    WHERE d.periodicidad = 'MENSUAL' AND NOT EXISTS (
        SELECT 1 FROM pagos.fact_indicador_pagos_mes x JOIN ref.dim_fecha f USING (fecha_id)
        WHERE x.indicador_pagos_id = d.indicador_pagos_id AND date_trunc('month', f.fecha) = g.mes)$q$),
('IND_V1', 'Monto mensual negativo o cero en un indicador de pagos', 'pagos.fact_indicador_pagos_mes', 'ERROR',
 $q$SELECT fecha_id, indicador_pagos_id, monto_musd FROM pagos.fact_indicador_pagos_mes WHERE monto_musd <= 0$q$)
ON CONFLICT (codigo) DO NOTHING;
