-- Series anuales del Documento estadístico de infraestructuras de mercado financiero (PDF).
-- Hoy solo pago directo (ACH-TETR), la única serie pública de ese sistema.
-- Perfil: docs/fuentes/bce_documento_estadistico.md.

CREATE TABLE IF NOT EXISTS staging_pagos.sistema_pago_anual (
    documento_anio          INT NOT NULL,        -- año del documento (snp-DEIMP<AAAA>.pdf)
    codigo_sistema          TEXT NOT NULL,
    anio                    INT NOT NULL,
    monto_musd              NUMERIC(20, 2) NOT NULL,
    operaciones_millones    NUMERIC(14, 2) NOT NULL,
    grado_desarrollo_veces  NUMERIC(10, 2) NOT NULL,
    pagina                  INT NOT NULL,
    fecha_publicacion       DATE NOT NULL,
    source_file             TEXT NOT NULL,
    fecha_carga             TIMESTAMPTZ NOT NULL DEFAULT now(),
    fecha_actualizacion     TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (documento_anio, codigo_sistema, anio)
);

CREATE TABLE IF NOT EXISTS pagos.fact_sistema_pago_anio (
    fecha_id                INT NOT NULL REFERENCES ref.dim_fecha,
    sistema_pago_id         INT NOT NULL REFERENCES pagos.dim_sistema_pago,
    monto_musd              NUMERIC(20, 2) NOT NULL,
    operaciones_millones    NUMERIC(14, 2) NOT NULL,
    grado_desarrollo_veces  NUMERIC(10, 2) NOT NULL,
    documento_anio          INT NOT NULL,
    fecha_publicacion       DATE NOT NULL,
    source_file             TEXT NOT NULL,
    fecha_carga             TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (fecha_id, sistema_pago_id)
);
COMMENT ON TABLE pagos.fact_sistema_pago_anio IS 'Valor y número de operaciones anuales de un sistema de pago según el Documento estadístico de infraestructuras de mercado financiero del BCE. Hoy: pago directo (ACH-TETR de Banred) desde 2015. Si varios documentos traen el mismo año, gana el más reciente.';
COMMENT ON COLUMN pagos.fact_sistema_pago_anio.fecha_id IS '31 de diciembre del año (AAAAMMDD).';
COMMENT ON COLUMN pagos.fact_sistema_pago_anio.sistema_pago_id IS 'Sistema (dim_sistema_pago).';
COMMENT ON COLUMN pagos.fact_sistema_pago_anio.monto_musd IS 'Valor pagado en el año, millones de USD (2 decimales, como se publica).';
COMMENT ON COLUMN pagos.fact_sistema_pago_anio.operaciones_millones IS 'Número de operaciones del año, en millones (2 decimales, como se publica).';
COMMENT ON COLUMN pagos.fact_sistema_pago_anio.grado_desarrollo_veces IS 'Grado de desarrollo que publica el BCE: valor del año / PIB, en veces (2 decimales).';
COMMENT ON COLUMN pagos.fact_sistema_pago_anio.documento_anio IS 'Año del documento de donde sale la cifra (snp-DEIMP<AAAA>.pdf).';
COMMENT ON COLUMN pagos.fact_sistema_pago_anio.fecha_publicacion IS 'Last-Modified del PDF en el servidor del BCE.';
COMMENT ON COLUMN pagos.fact_sistema_pago_anio.source_file IS 'Archivo de origen en data/raw/.';

INSERT INTO meta_pagos.regla_calidad (codigo, descripcion, tabla, severidad, consulta) VALUES
('ANU_D1', 'Sistema del documento anual fuera de dim_sistema_pago', 'staging_pagos.sistema_pago_anual', 'ERROR',
 $q$SELECT DISTINCT s.codigo_sistema FROM staging_pagos.sistema_pago_anual s
    LEFT JOIN pagos.dim_sistema_pago d USING (codigo_sistema) WHERE d.codigo_sistema IS NULL$q$),
('ANU_R1', 'Un documento más reciente cambia una cifra anual ya publicada (revisión)', 'staging_pagos.sistema_pago_anual', 'WARN',
 $q$SELECT a.codigo_sistema, a.anio, a.documento_anio AS doc_anterior, b.documento_anio AS doc_nuevo,
           a.monto_musd AS monto_anterior, b.monto_musd AS monto_nuevo
    FROM staging_pagos.sistema_pago_anual a
    JOIN staging_pagos.sistema_pago_anual b ON b.codigo_sistema = a.codigo_sistema AND b.anio = a.anio
         AND b.documento_anio > a.documento_anio
    WHERE (a.monto_musd, a.operaciones_millones) IS DISTINCT FROM (b.monto_musd, b.operaciones_millones)$q$),
('ANU_V1', 'Valor u operaciones anuales no positivos', 'pagos.fact_sistema_pago_anio', 'ERROR',
 $q$SELECT fecha_id, sistema_pago_id FROM pagos.fact_sistema_pago_anio WHERE monto_musd <= 0 OR operaciones_millones <= 0$q$)
ON CONFLICT (codigo) DO NOTHING;
