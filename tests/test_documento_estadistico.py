import pytest

from pagos_ecuador.fuentes.documento_estadistico.parser import (
    FormatoInesperado,
    leer_tetr,
    numero,
)

PAGINA = """Texto previo con 2019 7.860,42 millones (corrido un año: no se lee).
Tabla 9. Valor y número de operaciones de las Transferencias Electrónicas en Tiempo
Real (TETR)
Periodo 2015-2024
Año (USD millones) (millones) (USD millones) (Nro. de veces) Valor Operaciones
2015 741,30 2,56 97.209,56 0,01
2016 799,43 2,93 97.671,43 0,01 7,84% 14,74%
2024 39.983,76 169,38 124.676,07 0,32 56,90% 69,48%
Fuente: Banco Central del Ecuador
2025 1,00 1,00 1,00 0,01
"""


def test_numero_formato_bce():
    assert numero("39.983,76") == 39983.76
    assert numero("0,32") == 0.32


def test_lee_la_tabla_y_para_en_fuente():
    with pytest.raises(FormatoInesperado, match="no consecutivos"):
        leer_tetr(["otra página", PAGINA])


def test_lee_serie_consecutiva():
    pagina = PAGINA.replace("2024 39.983,76", "2017 39.983,76")
    vals = leer_tetr(["otra página", pagina])
    assert [v.anio for v in vals] == [2015, 2016, 2017]
    assert vals[-1].monto_musd == 39983.76
    assert vals[-1].operaciones_millones == 169.38
    assert vals[-1].grado_desarrollo_veces == 0.32
    assert vals[-1].pagina == 2
    assert {v.codigo_sistema for v in vals} == {"ACH_TETR"}


def test_sin_tabla_falla():
    with pytest.raises(FormatoInesperado):
        leer_tetr(["nada"])
