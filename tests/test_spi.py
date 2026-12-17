from datetime import date

import pytest

from pagos_ecuador.fuentes.spi.parser import ENCABEZADOS, FormatoInesperado, leer

FILAS = [
    ["2024", "LIQUIDADAS", "SECTOR PRIVADO", "BANCOS PRIVADOS", "08", "Agosto    ",
     "2024/Ago", "155295,47", "353", "1", "ACREDITADA" + " " * 90,
     "2024/08/07 00:00:00", "1600022"],
    ["2024", "", "SECTOR PÚBLICO", "E. FIN. PÚBLICAS", "08", "Agosto    ", "2024/Ago",
     "-8,82", "1", "4", "RECHAZADA CUENTA BLOQUEADA   ", "2024/08/07 00:00:00", ""],
]  # fmt: skip


def _csv(tmp_path, filas, encabezado=None):
    def linea(valores):
        return ",".join(f'"{v}"' for v in valores)

    ruta = tmp_path / "spi.csv"
    texto = "\n".join(
        [linea(encabezado or ENCABEZADOS["ordenante"])] + [linea(f) for f in filas]
    )
    ruta.write_text(texto + "\n", encoding="utf-8")
    return ruta


def test_lee_y_tipa(tmp_path):
    (df,) = list(leer(_csv(tmp_path, FILAS), "ordenante"))
    a, b = df.to_dict("records")
    assert a["fecha"] == date(2024, 8, 7)
    assert a["monto_usd"] == 155295.47 and a["operaciones_n"] == 353
    assert a["estado_codigo"] == 1 and a["estado_nombre"] == "ACREDITADA"
    assert a["ordenadas"] == "LIQUIDADAS"
    assert b["sector_ordenante"] == "E. FIN. PÚBLICAS"
    assert b["monto_usd"] == -8.82 and b["cuenta_bce_beneficiaria"] == ""


def test_encabezado_distinto_falla(tmp_path):
    enc = list(ENCABEZADOS["ordenante"])
    enc[1] = "ORDENES"
    with pytest.raises(FormatoInesperado):
        list(leer(_csv(tmp_path, FILAS, enc), "ordenante"))


@pytest.mark.parametrize(
    "col, valor",
    [
        (0, "2023"),
        (1, "PENDIENTES"),
        (9, "X"),
        (12, "16-0022"),
        (3, "BANCOS PRIVADOS�"),
    ],
)
def test_valores_inesperados_fallan(tmp_path, col, valor):
    fila = list(FILAS[0])
    fila[col] = valor
    with pytest.raises(FormatoInesperado):
        list(leer(_csv(tmp_path, [fila]), "ordenante"))


def test_beneficiario(tmp_path):
    fila = ["2026", "LIQUIDADAS", "07", "Julio     ", "2026/Jul", "137010,5",
            "COOPERATIVAS DE AHORRO Y CRÉDITO", "146", "SECTOR FINANCIERO POPULAR Y SOLIDARIO",
            "1700028", "1", "ACREDITADA   ", "2026/07/24 00:00:00"]  # fmt: skip
    (df,) = list(
        leer(_csv(tmp_path, [fila], ENCABEZADOS["beneficiario"]), "beneficiario")
    )
    (r,) = df.to_dict("records")
    assert r["sector_beneficiario"] == "COOPERATIVAS DE AHORRO Y CRÉDITO"
    assert (
        r["clasificacion_sector_beneficiario"]
        == "SECTOR FINANCIERO POPULAR Y SOLIDARIO"
    )
    assert r["monto_usd"] == 137010.5 and r["fecha"] == date(2026, 7, 24)
