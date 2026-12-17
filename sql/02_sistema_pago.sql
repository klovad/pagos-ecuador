-- Catálogo de sistemas de pago que publica el BCE. Lo comparten todas las fuentes.
-- Nombres y administrador, tal como los nombra el portal del BCE (menú "Medios y sistemas
-- de pago") y el Documento estadístico de infraestructuras de mercado financiero 2024.

CREATE TABLE IF NOT EXISTS pagos.dim_sistema_pago (
    sistema_pago_id  SERIAL PRIMARY KEY,
    codigo_sistema   TEXT NOT NULL UNIQUE,
    nombre           TEXT NOT NULL,
    administrador    TEXT NOT NULL,
    nota             TEXT NOT NULL
);
COMMENT ON TABLE pagos.dim_sistema_pago IS 'Sistemas de pago y compensación que liquida el BCE, más la red de pago directo (ACH-TETR de Banred), que se compensa fuera del BCE y se liquida en la CCE. Una fila por sistema.';
COMMENT ON COLUMN pagos.dim_sistema_pago.sistema_pago_id IS 'Llave sustituta.';
COMMENT ON COLUMN pagos.dim_sistema_pago.codigo_sistema IS 'Sigla del BCE: SPI, SCI, CCC, CCE, SPL, RRP o ACH_TETR.';
COMMENT ON COLUMN pagos.dim_sistema_pago.nombre IS 'Nombre del sistema como lo publica el BCE.';
COMMENT ON COLUMN pagos.dim_sistema_pago.administrador IS 'Quién opera el sistema: BCE o Banred.';
COMMENT ON COLUMN pagos.dim_sistema_pago.nota IS 'Qué liquida el sistema, según el BCE.';

INSERT INTO pagos.dim_sistema_pago (codigo_sistema, nombre, administrador, nota) VALUES
('SPI', 'Sistema de Pagos Interbancarios', 'BCE',
 'Transferencias electrónicas en tiempo diferido entre cuentas de clientes de entidades financieras distintas, del sector público y privado. Tres cortes de liquidación al día.'),
('SCI', 'Sistema de Cobros Interbancarios', 'BCE',
 'Débitos y cargos autorizados entre entidades financieras públicas y privadas.'),
('CCC', 'Cámara de Compensación de Cheques', 'BCE',
 'Compensación y liquidación de cheques del sector público y privado.'),
('CCE', 'Cámara de Compensación Especializada', 'BCE',
 'Liquida los resultados netos de compensación de medios de pago distintos del cheque (entre ellos el pago directo) en las cuentas de liquidación de las entidades en el BCE.'),
('SPL', 'Sistema de Pagos en Línea', 'BCE',
 'Pagos de alto valor liquidados en tiempo real en el BCE.'),
('RRP', 'Recaudación de Recursos Públicos', 'BCE',
 'Recaudación de impuestos y servicios básicos a través de las entidades financieras.'),
('ACH_TETR', 'Pago directo (transferencias electrónicas en tiempo real, ACH-TETR)', 'Banred',
 'Transferencias en tiempo real con acreditación inmediata entre clientes de entidades de la red; Banred compensa y el BCE liquida en la CCE.')
ON CONFLICT (codigo_sistema) DO NOTHING;
