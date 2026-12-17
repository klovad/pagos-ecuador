import re

import pytest

from pagos_ecuador.migrate import archivos_migracion


def _sql_sin_comentarios(p) -> str:
    return "\n".join(
        linea.split("--")[0] for linea in p.read_text(encoding="utf-8").splitlines()
    )


# Sentencias cuyo objeto DESTINO está en ref. Leer ref (REFERENCES ref.dim_fecha,
# JOIN ref.x) está permitido; escribirlo no (G3: su dueño es empresas-ecuador).
_DESTINO_REF = re.compile(
    r"\b(?:CREATE\s+(?:OR\s+REPLACE\s+)?(?:TABLE|VIEW|MATERIALIZED\s+VIEW|FUNCTION)"
    r"|ALTER\s+(?:TABLE|VIEW)|DROP\s+(?:TABLE|VIEW|INDEX)|INSERT\s+INTO|UPDATE"
    r"|DELETE\s+FROM|TRUNCATE(?:\s+TABLE)?|COMMENT\s+ON\s+(?:TABLE|VIEW|COLUMN))"
    r"\s+(?:IF\s+(?:NOT\s+)?EXISTS\s+)?(?:ONLY\s+)?ref\.",
    flags=re.I,
)
_INDICE_REF = re.compile(r"\bCREATE\s+(?:UNIQUE\s+)?INDEX\b[^;]*?\bON\s+ref\.", re.I)
_ESQUEMA_REF = re.compile(r"CREATE\s+SCHEMA[^;]*\bref\b", re.I)


def escribe_en_ref(sql: str) -> bool:
    sql = re.sub(r"\$q\$.*?\$q\$", "", sql, flags=re.S)  # consultas de calidad
    return bool(
        _DESTINO_REF.search(sql) or _INDICE_REF.search(sql) or _ESQUEMA_REF.search(sql)
    )


def test_migraciones_en_orden_e_ignora_otros_archivos(tmp_path):
    for nombre in ["10_b.sql", "02_a.sql", "notas.sql"]:
        (tmp_path / nombre).write_text("SELECT 1;", encoding="utf-8")
    (tmp_path / "admin").mkdir()
    (tmp_path / "admin" / "05_x.sql").write_text("SELECT 1;", encoding="utf-8")
    assert [p.name for p in archivos_migracion(tmp_path)] == ["02_a.sql", "10_b.sql"]


def test_numeros_de_migracion_unicos():
    numeros = [p.name[:2] for p in archivos_migracion()]
    assert len(numeros) == len(set(numeros))


def test_migraciones_no_tocan_esquemas_de_bancos():
    # meta / staging / marts son de benchmark-bancos (misma base): solo se nombran en comentarios.
    for p in archivos_migracion():
        sql = re.sub(r"\$q\$.*?\$q\$|'[^']*'", "", _sql_sin_comentarios(p), flags=re.S)
        assert not re.search(r"\b(meta|staging|marts)\.", sql), p.name


def test_migraciones_no_escriben_en_ref():
    for p in archivos_migracion():
        assert not escribe_en_ref(_sql_sin_comentarios(p)), p.name


@pytest.mark.parametrize(
    "sql, escribe",
    [
        ("CREATE TABLE x.t (f INT REFERENCES ref.dim_fecha);", False),
        ("SELECT * FROM x JOIN ref.dim_fecha d USING (fecha_id);", False),
        ("INSERT INTO ref.dim_pais VALUES (1);", True),
        ("CREATE TABLE IF NOT EXISTS ref.nueva (a INT);", True),
        ("UPDATE ref.dim_canton SET x = 1;", True),
        ("CREATE INDEX i ON ref.dim_fecha (anio);", True),
        ("COMMENT ON TABLE ref.dim_fecha IS 'x';", True),
        ("CREATE SCHEMA IF NOT EXISTS ref;", True),
    ],
)
def test_detector_de_escrituras_en_ref(sql, escribe):
    assert escribe_en_ref(sql) is escribe
