-- SPI diario desde Síntesis, dos reportes con la misma cifra total:
--   lado ordenante:    día × sector ordenante × estado final × cuenta beneficiaria en el BCE
--   lado beneficiario: día × sector beneficiario × estado final × cuenta beneficiaria
-- No se cruzan entre sí: el reporte beneficiario no abre por sector ordenante, y el sector de
-- una cuenta cambia con el tiempo. Perfil: docs/fuentes/bce_sintesis_spi.md.

CREATE TABLE IF NOT EXISTS staging_pagos.spi_ordenante_dia (
    fecha                    DATE NOT NULL,
    grupo_sector_ordenante   TEXT NOT NULL,
    sector_ordenante         TEXT NOT NULL,
    estado_codigo            SMALLINT NOT NULL,
    estado_nombre            TEXT NOT NULL,
    ordenadas                TEXT NOT NULL CHECK (ordenadas IN ('LIQUIDADAS', '')),
    cuenta_bce_beneficiaria  TEXT NOT NULL,     -- '' cuando la fuente no la trae
    monto_usd                NUMERIC(18, 2) NOT NULL,
    operaciones_n            BIGINT NOT NULL,
    fecha_publicacion        DATE NOT NULL,     -- día de la exportación
    source_file              TEXT NOT NULL,
    fecha_carga              TIMESTAMPTZ NOT NULL DEFAULT now(),
    fecha_actualizacion      TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (fecha, sector_ordenante, estado_codigo, cuenta_bce_beneficiaria)
);

CREATE TABLE IF NOT EXISTS staging_pagos.spi_beneficiario_dia (
    fecha                              DATE NOT NULL,
    sector_beneficiario                TEXT NOT NULL,
    clasificacion_sector_beneficiario  TEXT NOT NULL,
    estado_codigo                      SMALLINT NOT NULL,
    estado_nombre                      TEXT NOT NULL,
    ordenadas                          TEXT NOT NULL CHECK (ordenadas IN ('LIQUIDADAS', '')),
    cuenta_bce_beneficiaria            TEXT NOT NULL,
    monto_usd                          NUMERIC(18, 2) NOT NULL,
    operaciones_n                      BIGINT NOT NULL,
    fecha_publicacion                  DATE NOT NULL,
    source_file                        TEXT NOT NULL,
    fecha_carga                        TIMESTAMPTZ NOT NULL DEFAULT now(),
    fecha_actualizacion                TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (fecha, sector_beneficiario, estado_codigo, cuenta_bce_beneficiaria)
);

CREATE TABLE IF NOT EXISTS pagos.dim_sector_participante (
    sector_participante_id  SERIAL PRIMARY KEY,
    sector                  TEXT NOT NULL UNIQUE,
    grupo_sector            TEXT NOT NULL,
    clasificacion           TEXT NOT NULL
);
COMMENT ON TABLE pagos.dim_sector_participante IS 'Sector de la entidad que participa en el SPI, tal como lo nombra Síntesis del BCE (BANCOS PRIVADOS, COOPERATIVAS DE AHORRO Y CRÉDITO, E. FIN. PÚBLICAS, BANCO CENTRAL DEL ECUADOR, ...).';
COMMENT ON COLUMN pagos.dim_sector_participante.sector_participante_id IS 'Llave sustituta.';
COMMENT ON COLUMN pagos.dim_sector_participante.sector IS 'Sector Entidad, literal de la fuente.';
COMMENT ON COLUMN pagos.dim_sector_participante.grupo_sector IS 'Grupo Sector Entidad Ordenante del reporte Público/Privado: BANCO CENTRAL DEL ECUADOR, SECTOR PRIVADO o SECTOR PÚBLICO. NO INFORMADO si el sector solo aparece como beneficiario.';
COMMENT ON COLUMN pagos.dim_sector_participante.clasificacion IS 'Clasificación Sector Beneficiario del reporte de beneficiarios (SECTOR FINANCIERO PRIVADO, POPULAR Y SOLIDARIO, PÚBLICO, BANCO CENTRAL DEL ECUADOR, SEDPES). NO INFORMADO si el sector solo aparece como ordenante.';

CREATE TABLE IF NOT EXISTS pagos.dim_estado_orden (
    estado_orden_id  SERIAL PRIMARY KEY,
    codigo_estado    SMALLINT NOT NULL UNIQUE,
    nombre_estado    TEXT NOT NULL,
    liquidada        BOOLEAN NOT NULL
);
COMMENT ON TABLE pagos.dim_estado_orden IS 'Estado final de una orden de pago del SPI: 1 ACREDITADA (liquidada) o el motivo del rechazo.';
COMMENT ON COLUMN pagos.dim_estado_orden.estado_orden_id IS 'Llave sustituta.';
COMMENT ON COLUMN pagos.dim_estado_orden.codigo_estado IS 'Codigo Ifi de Síntesis: es el código del estado final, no de una entidad.';
COMMENT ON COLUMN pagos.dim_estado_orden.nombre_estado IS 'Nombre Estado Final, literal de la fuente sin los espacios de relleno.';
COMMENT ON COLUMN pagos.dim_estado_orden.liquidada IS 'true si la fuente marca la orden como LIQUIDADAS (columna ORDENADAS). Solo esas suman al SPI oficial.';

CREATE TABLE IF NOT EXISTS pagos.dim_cuenta_bce (
    cuenta_bce_id   SERIAL PRIMARY KEY,
    numero_cuenta   TEXT NOT NULL UNIQUE,
    estado_cuenta   TEXT NOT NULL CHECK (estado_cuenta IN ('INFORMADA', 'SIN_CUENTA_EN_FUENTE'))
);
COMMENT ON TABLE pagos.dim_cuenta_bce IS 'Cuenta corriente en el BCE de la entidad beneficiaria de una orden del SPI. La fuente no dice a qué entidad pertenece: no se infiere (G7). Su sector puede cambiar en el tiempo, por eso va en fact_spi_beneficiario_dia y no aquí. Patrón G12: la fila SIN_CUENTA_EN_FUENTE representa las órdenes sin cuenta.';
COMMENT ON COLUMN pagos.dim_cuenta_bce.cuenta_bce_id IS 'Llave sustituta.';
COMMENT ON COLUMN pagos.dim_cuenta_bce.numero_cuenta IS 'Cta Cte Ben de Síntesis (7 u 8 dígitos), o vacío para la fila SIN_CUENTA_EN_FUENTE.';
COMMENT ON COLUMN pagos.dim_cuenta_bce.estado_cuenta IS 'INFORMADA o SIN_CUENTA_EN_FUENTE (la fuente trae la cuenta vacía).';

CREATE TABLE IF NOT EXISTS pagos.fact_spi_dia (
    fecha_id                 INT NOT NULL REFERENCES ref.dim_fecha,
    sector_ordenante_id      INT NOT NULL REFERENCES pagos.dim_sector_participante,
    estado_orden_id          INT NOT NULL REFERENCES pagos.dim_estado_orden,
    cuenta_beneficiaria_id   INT NOT NULL REFERENCES pagos.dim_cuenta_bce,
    monto_usd                NUMERIC(18, 2) NOT NULL,
    operaciones_n            BIGINT NOT NULL,
    fecha_publicacion        DATE NOT NULL,
    source_file              TEXT NOT NULL,
    fecha_carga              TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (fecha_id, sector_ordenante_id, estado_orden_id, cuenta_beneficiaria_id)
);
COMMENT ON TABLE pagos.fact_spi_dia IS 'Órdenes del SPI por día hábil, sector de la entidad ordenante, estado final y cuenta beneficiaria en el BCE, desde 2002-08-28. Incluye las rechazadas: el SPI oficial es la suma de las liquidadas (dim_estado_orden.liquidada). Sin personas.';
COMMENT ON COLUMN pagos.fact_spi_dia.fecha_id IS 'Día de la orden (AAAAMMDD).';
COMMENT ON COLUMN pagos.fact_spi_dia.sector_ordenante_id IS 'Sector de la entidad ordenante (dim_sector_participante).';
COMMENT ON COLUMN pagos.fact_spi_dia.estado_orden_id IS 'Estado final (dim_estado_orden).';
COMMENT ON COLUMN pagos.fact_spi_dia.cuenta_beneficiaria_id IS 'Cuenta en el BCE de la entidad beneficiaria (dim_cuenta_bce).';
COMMENT ON COLUMN pagos.fact_spi_dia.monto_usd IS 'Valor de las órdenes en USD. Hay pocos valores negativos en la fuente (órdenes rechazadas); se guardan tal cual.';
COMMENT ON COLUMN pagos.fact_spi_dia.operaciones_n IS 'Número de órdenes (No. Registros).';
COMMENT ON COLUMN pagos.fact_spi_dia.fecha_publicacion IS 'Día en que se exportó de Síntesis.';
COMMENT ON COLUMN pagos.fact_spi_dia.source_file IS 'Archivo de origen en data/raw/.';

CREATE TABLE IF NOT EXISTS pagos.fact_spi_beneficiario_dia (
    fecha_id                 INT NOT NULL REFERENCES ref.dim_fecha,
    sector_beneficiario_id   INT NOT NULL REFERENCES pagos.dim_sector_participante,
    estado_orden_id          INT NOT NULL REFERENCES pagos.dim_estado_orden,
    cuenta_beneficiaria_id   INT NOT NULL REFERENCES pagos.dim_cuenta_bce,
    monto_usd                NUMERIC(18, 2) NOT NULL,
    operaciones_n            BIGINT NOT NULL,
    fecha_publicacion        DATE NOT NULL,
    source_file              TEXT NOT NULL,
    fecha_carga              TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (fecha_id, sector_beneficiario_id, estado_orden_id, cuenta_beneficiaria_id)
);
COMMENT ON TABLE pagos.fact_spi_beneficiario_dia IS 'Órdenes del SPI por día hábil, sector de la entidad beneficiaria, estado final y cuenta beneficiaria en el BCE (reporte SPI Sectores Entidades Beneficiarias). Misma cifra total que fact_spi_dia, abierta por el lado que recibe. Sin personas.';
COMMENT ON COLUMN pagos.fact_spi_beneficiario_dia.fecha_id IS 'Día de la orden (AAAAMMDD).';
COMMENT ON COLUMN pagos.fact_spi_beneficiario_dia.sector_beneficiario_id IS 'Sector de la entidad beneficiaria ese día (dim_sector_participante).';
COMMENT ON COLUMN pagos.fact_spi_beneficiario_dia.estado_orden_id IS 'Estado final (dim_estado_orden).';
COMMENT ON COLUMN pagos.fact_spi_beneficiario_dia.cuenta_beneficiaria_id IS 'Cuenta en el BCE de la entidad beneficiaria (dim_cuenta_bce).';
COMMENT ON COLUMN pagos.fact_spi_beneficiario_dia.monto_usd IS 'Valor de las órdenes en USD.';
COMMENT ON COLUMN pagos.fact_spi_beneficiario_dia.operaciones_n IS 'Número de órdenes (No. Registros).';
COMMENT ON COLUMN pagos.fact_spi_beneficiario_dia.fecha_publicacion IS 'Día en que se exportó de Síntesis.';
COMMENT ON COLUMN pagos.fact_spi_beneficiario_dia.source_file IS 'Archivo de origen en data/raw/.';

INSERT INTO meta_pagos.regla_calidad (codigo, descripcion, tabla, severidad, consulta) VALUES
('SPI_D1', 'Un código de estado del SPI cambia de nombre o de marca de liquidación', 'staging_pagos.spi_ordenante_dia', 'ERROR',
 $q$SELECT estado_codigo, array_agg(DISTINCT estado_nombre) AS nombres, array_agg(DISTINCT ordenadas) AS ordenadas
    FROM staging_pagos.spi_ordenante_dia GROUP BY estado_codigo
    HAVING count(DISTINCT estado_nombre) > 1 OR count(DISTINCT ordenadas) > 1$q$),
('SPI_D2', 'Un sector aparece con dos grupos o dos clasificaciones', 'pagos.dim_sector_participante', 'ERROR',
 $q$SELECT 'grupo' AS atributo, sector_ordenante AS sector FROM staging_pagos.spi_ordenante_dia
    GROUP BY sector_ordenante HAVING count(DISTINCT grupo_sector_ordenante) > 1
    UNION ALL
    SELECT 'clasificacion', sector_beneficiario FROM staging_pagos.spi_beneficiario_dia
    GROUP BY sector_beneficiario HAVING count(DISTINCT clasificacion_sector_beneficiario) > 1$q$),
('SPI_D3', 'Un código de estado tiene otro nombre en el reporte de beneficiarios', 'staging_pagos.spi_beneficiario_dia', 'ERROR',
 $q$SELECT DISTINCT b.estado_codigo, b.estado_nombre, e.nombre_estado FROM staging_pagos.spi_beneficiario_dia b
    JOIN pagos.dim_estado_orden e ON e.codigo_estado = b.estado_codigo
    WHERE b.estado_nombre <> e.nombre_estado OR (b.ordenadas = 'LIQUIDADAS') <> e.liquidada$q$),
('SPI_F1', 'Fila de staging del SPI que no llegó a fact_spi_dia', 'pagos.fact_spi_dia', 'ERROR',
 $q$SELECT s.fecha, s.sector_ordenante, s.estado_codigo, s.cuenta_bce_beneficiaria
    FROM staging_pagos.spi_ordenante_dia s
    LEFT JOIN ref.dim_fecha f ON f.fecha = s.fecha
    LEFT JOIN pagos.dim_sector_participante sp ON sp.sector = s.sector_ordenante
    LEFT JOIN pagos.dim_estado_orden e ON e.codigo_estado = s.estado_codigo
    LEFT JOIN pagos.dim_cuenta_bce c ON c.numero_cuenta = s.cuenta_bce_beneficiaria
    LEFT JOIN pagos.fact_spi_dia x ON x.fecha_id = f.fecha_id AND x.sector_ordenante_id = sp.sector_participante_id
         AND x.estado_orden_id = e.estado_orden_id AND x.cuenta_beneficiaria_id = c.cuenta_bce_id
    WHERE x.fecha_id IS NULL$q$),
('SPI_F2', 'Fila de staging del lado beneficiario que no llegó a fact_spi_beneficiario_dia', 'pagos.fact_spi_beneficiario_dia', 'ERROR',
 $q$SELECT s.fecha, s.sector_beneficiario, s.estado_codigo, s.cuenta_bce_beneficiaria
    FROM staging_pagos.spi_beneficiario_dia s
    LEFT JOIN ref.dim_fecha f ON f.fecha = s.fecha
    LEFT JOIN pagos.dim_sector_participante sp ON sp.sector = s.sector_beneficiario
    LEFT JOIN pagos.dim_estado_orden e ON e.codigo_estado = s.estado_codigo
    LEFT JOIN pagos.dim_cuenta_bce c ON c.numero_cuenta = s.cuenta_bce_beneficiaria
    LEFT JOIN pagos.fact_spi_beneficiario_dia x ON x.fecha_id = f.fecha_id AND x.sector_beneficiario_id = sp.sector_participante_id
         AND x.estado_orden_id = e.estado_orden_id AND x.cuenta_beneficiaria_id = c.cuenta_bce_id
    WHERE x.fecha_id IS NULL$q$),
('SPI_C2', 'En un día que ambos reportes cubren, el lado ordenante y el beneficiario no suman lo mismo por estado y cuenta, ±1 USD', 'pagos.fact_spi_dia', 'WARN',
 $q$WITH o AS (SELECT fecha_id, estado_orden_id, cuenta_beneficiaria_id, sum(monto_usd) AS monto, sum(operaciones_n) AS n
               FROM pagos.fact_spi_dia GROUP BY 1, 2, 3),
         b AS (SELECT fecha_id, estado_orden_id, cuenta_beneficiaria_id, sum(monto_usd) AS monto, sum(operaciones_n) AS n
               FROM pagos.fact_spi_beneficiario_dia GROUP BY 1, 2, 3),
         r AS (SELECT greatest((SELECT min(fecha_id) FROM pagos.fact_spi_dia), (SELECT min(fecha_id) FROM pagos.fact_spi_beneficiario_dia)) AS ini,
                      least((SELECT max(fecha_id) FROM pagos.fact_spi_dia), (SELECT max(fecha_id) FROM pagos.fact_spi_beneficiario_dia)) AS fin)
    SELECT coalesce(o.fecha_id, b.fecha_id) AS fecha_id, coalesce(o.estado_orden_id, b.estado_orden_id) AS estado_orden_id,
           coalesce(o.cuenta_beneficiaria_id, b.cuenta_beneficiaria_id) AS cuenta_id, o.monto AS ordenante, b.monto AS beneficiario
    FROM o FULL JOIN b USING (fecha_id, estado_orden_id, cuenta_beneficiaria_id), r
    WHERE coalesce(o.fecha_id, b.fecha_id) BETWEEN r.ini AND r.fin
      AND (abs(coalesce(o.monto, 0) - coalesce(b.monto, 0)) > 1 OR coalesce(o.n, 0) <> coalesce(b.n, 0))$q$),
('SPI_C1', 'SPI liquidado del mes (Síntesis) distinto del indicador mensual del portal, ±1 musd', 'pagos.fact_spi_dia', 'WARN',
 $q$SELECT m.mes, m.monto_musd AS sintesis_musd, i.monto_musd AS portal_musd
    FROM (SELECT date_trunc('month', f.fecha)::date AS mes, sum(x.monto_usd) / 1e6 AS monto_musd
          FROM pagos.fact_spi_dia x JOIN ref.dim_fecha f USING (fecha_id)
          JOIN pagos.dim_estado_orden e USING (estado_orden_id) WHERE e.liquidada GROUP BY 1) m
    JOIN (SELECT date_trunc('month', f.fecha)::date AS mes, x.monto_musd
          FROM pagos.fact_indicador_pagos_mes x JOIN ref.dim_fecha f USING (fecha_id)
          JOIN pagos.dim_indicador_pagos d USING (indicador_pagos_id) WHERE d.codigo_variable = 'val_ind_0001') i USING (mes)
    WHERE abs(m.monto_musd - i.monto_musd) > 1$q$)
ON CONFLICT (codigo) DO NOTHING;

CREATE OR REPLACE VIEW pagos.vw_spi_mes AS
SELECT date_trunc('month', f.fecha)::date AS mes,
       s.grupo_sector AS grupo_sector_ordenante,
       s.sector AS sector_ordenante,
       sum(x.monto_usd) FILTER (WHERE e.liquidada) / 1e6 AS liquidado_musd,
       sum(x.operaciones_n) FILTER (WHERE e.liquidada) AS liquidadas_n,
       coalesce(sum(x.monto_usd) FILTER (WHERE NOT e.liquidada), 0) / 1e6 AS rechazado_musd,
       coalesce(sum(x.operaciones_n) FILTER (WHERE NOT e.liquidada), 0) AS rechazadas_n
FROM pagos.fact_spi_dia x
JOIN ref.dim_fecha f USING (fecha_id)
JOIN pagos.dim_sector_participante s ON s.sector_participante_id = x.sector_ordenante_id
JOIN pagos.dim_estado_orden e USING (estado_orden_id)
GROUP BY 1, 2, 3;
COMMENT ON VIEW pagos.vw_spi_mes IS 'SPI mensual por sector de la entidad ordenante: liquidado (el SPI oficial) y rechazado. El último mes puede estar incompleto (ver max(fecha) en fact_spi_dia).';

CREATE OR REPLACE VIEW pagos.vw_spi_rechazo_mes AS
SELECT date_trunc('month', f.fecha)::date AS mes,
       e.codigo_estado, e.nombre_estado,
       sum(x.operaciones_n) AS rechazadas_n,
       sum(x.monto_usd) / 1e6 AS rechazado_musd
FROM pagos.fact_spi_dia x
JOIN ref.dim_fecha f USING (fecha_id)
JOIN pagos.dim_estado_orden e USING (estado_orden_id)
WHERE NOT e.liquidada
GROUP BY 1, 2, 3;
COMMENT ON VIEW pagos.vw_spi_rechazo_mes IS 'Órdenes del SPI rechazadas por mes y motivo (estado final).';

CREATE OR REPLACE VIEW pagos.vw_spi_beneficiario_mes AS
SELECT date_trunc('month', f.fecha)::date AS mes,
       s.clasificacion AS clasificacion_sector_beneficiario,
       s.sector AS sector_beneficiario,
       sum(x.monto_usd) FILTER (WHERE e.liquidada) / 1e6 AS liquidado_musd,
       sum(x.operaciones_n) FILTER (WHERE e.liquidada) AS liquidadas_n,
       coalesce(sum(x.monto_usd) FILTER (WHERE NOT e.liquidada), 0) / 1e6 AS rechazado_musd,
       coalesce(sum(x.operaciones_n) FILTER (WHERE NOT e.liquidada), 0) AS rechazadas_n
FROM pagos.fact_spi_beneficiario_dia x
JOIN ref.dim_fecha f USING (fecha_id)
JOIN pagos.dim_sector_participante s ON s.sector_participante_id = x.sector_beneficiario_id
JOIN pagos.dim_estado_orden e USING (estado_orden_id)
GROUP BY 1, 2, 3;
COMMENT ON VIEW pagos.vw_spi_beneficiario_mes IS 'SPI mensual por sector de la entidad beneficiaria: liquidado y rechazado. El último mes puede estar incompleto.';
