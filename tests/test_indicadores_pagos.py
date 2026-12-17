import json
from datetime import date

import pytest

from pagos_ecuador.fuentes.indicadores_pagos import _fin_de_mes
from pagos_ecuador.fuentes.indicadores_pagos.parser import FormatoInesperado, leer


def _fila(**cambios):
    fila = {
        "Indicador": "Sistema de Pagos Interbancarios",
        "Código Variable Dinámica": "val_ind_0001",
        "Fecha": "2026-10-02",
        "Carga": "2026-11-23",
        "Periodicidad": "M",
        "Valor": 19366.2,
        "Medida": "Millones de USD",
        "Segmento": "Indicadores Económicos",
    }
    fila.update(cambios)
    return fila


def _json(tmp_path, filas):
    ruta = tmp_path / "datos_pagos.json"
    ruta.write_text(
        json.dumps({"view_ind_pagos": filas}, ensure_ascii=False), encoding="utf-8"
    )
    return ruta


def test_mensual_toma_el_mes_aunque_la_fecha_no_sea_dia_1(tmp_path):
    (v,) = leer(_json(tmp_path, [_fila()]))
    assert v.periodicidad == "MENSUAL"
    assert v.periodo == date(2026, 10, 1)
    assert v.fecha_fuente == date(2026, 10, 2)


def test_anual(tmp_path):
    (v,) = leer(_json(tmp_path, [_fila(Periodicidad="A", Fecha="2025-01-01", Medida="Porcentaje",
                                       **{"Código Variable Dinámica": "val_ind_0002"})]))  # fmt: skip
    assert (v.periodicidad, v.periodo, v.medida) == (
        "ANUAL",
        date(2025, 1, 1),
        "Porcentaje",
    )


@pytest.mark.parametrize(
    "cambio",
    [{"Periodicidad": "T"}, {"Medida": "Miles de USD"}, {"Extra": 1}],
)
def test_formato_inesperado_falla(tmp_path, cambio):
    with pytest.raises(FormatoInesperado):
        leer(_json(tmp_path, [_fila(**cambio)]))


def test_mes_repetido_falla(tmp_path):
    with pytest.raises(FormatoInesperado):
        leer(_json(tmp_path, [_fila(), _fila(Fecha="2026-10-05")]))


def test_fin_de_mes():
    assert _fin_de_mes(date(2026, 2, 1)) == date(2026, 2, 28)
    assert _fin_de_mes(date(2026, 12, 1)) == date(2026, 12, 31)
