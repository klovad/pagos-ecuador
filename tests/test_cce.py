from datetime import date

import pytest

from pagos_ecuador.fuentes.cce import ENCABEZADO, FormatoInesperado, leer


def _csv(tmp_path, filas, encabezado=ENCABEZADO):
    def linea(v):
        return ",".join(f'"{x}"' for x in v)

    ruta = tmp_path / "cce.csv"
    ruta.write_text(
        "\n".join([linea(encabezado)] + [linea(f) for f in filas]) + "\n",
        encoding="utf-8",
    )
    return ruta


BIL = ["2026", "2026/Oct", "10", "Oct", "Octubre   ", "10", "2842721049,07", ""]
VIEJA = ["2008", "2008/Jul", "7", "Jul", "Julio     ", "07", "", "2350693,69"]


def test_lee_medidas_y_nulos(tmp_path):
    df = leer(_csv(tmp_path, [BIL, VIEJA])).set_index("periodo")
    assert df.loc[date(2026, 10, 1), "monto_ordenado_bilateral_usd"] == 2842721049.07
    assert df["haber_multilateral_usd"].isna()[date(2026, 10, 1)]
    assert df.loc[date(2008, 7, 1), "haber_multilateral_usd"] == 2350693.69


@pytest.mark.parametrize(
    "fila",
    [
        BIL[:6] + ["", ""],  # mes sin medidas
        BIL[:2] + ["9"] + BIL[3:],  # Mes y Mes alfanumérico no coinciden
    ],
)
def test_formato_inesperado(tmp_path, fila):
    with pytest.raises(FormatoInesperado):
        leer(_csv(tmp_path, [fila]))


def test_mes_repetido(tmp_path):
    with pytest.raises(FormatoInesperado):
        leer(_csv(tmp_path, [BIL, BIL]))
