"""Lector de `datos_pagos.json` (perfil: docs/fuentes/bce_indicadores_pagos.md).

Una lista `view_ind_pagos` con una fila por indicador y periodo. La `Fecha` de un dato
mensual cae entre el día 1 y el 4 del mes (fecha de corte del BCE, no fin de mes): el
periodo es el mes. El anual trae el 1 de enero.
"""

from __future__ import annotations

import json
from dataclasses import dataclass
from datetime import date
from pathlib import Path

VISTA = "view_ind_pagos"
COLUMNAS = {
    "Indicador",
    "Código Variable Dinámica",
    "Fecha",
    "Carga",
    "Periodicidad",
    "Valor",
    "Medida",
    "Segmento",
}
PERIODICIDAD = {"M": "MENSUAL", "A": "ANUAL"}
MEDIDAS = {"Millones de USD", "Porcentaje"}


class FormatoInesperado(ValueError):
    pass


@dataclass(frozen=True)
class Valor:
    codigo_variable: str
    indicador: str
    segmento: str
    periodicidad: str  # MENSUAL / ANUAL
    periodo: date  # 1.º del mes o 1-ene
    fecha_fuente: date  # `Fecha` tal como viene
    medida: str
    valor: float
    fecha_carga_fuente: date


def leer(ruta: Path) -> list[Valor]:
    texto = ruta.read_bytes().decode("utf-8-sig")
    if "�" in texto:
        raise FormatoInesperado(f"{ruta.name}: trae U+FFFD (codificación rota)")
    datos = json.loads(texto)
    if VISTA not in datos:
        raise FormatoInesperado(f"{ruta.name}: falta la vista {VISTA}")
    out: list[Valor] = []
    vistos: set[tuple] = set()
    for i, fila in enumerate(datos[VISTA], start=1):
        if set(fila) != COLUMNAS:
            raise FormatoInesperado(f"fila {i}: columnas {sorted(fila)}")
        per = PERIODICIDAD.get(fila["Periodicidad"])
        if per is None:
            raise FormatoInesperado(f"fila {i}: periodicidad {fila['Periodicidad']!r}")
        if fila["Medida"] not in MEDIDAS:
            raise FormatoInesperado(f"fila {i}: medida {fila['Medida']!r}")
        f = date.fromisoformat(fila["Fecha"])
        periodo = f.replace(day=1) if per == "MENSUAL" else f.replace(month=1, day=1)
        if per == "ANUAL" and (f.month, f.day) != (1, 1):
            raise FormatoInesperado(f"fila {i}: anual con fecha {f}")
        llave = (fila["Código Variable Dinámica"], per, periodo)
        if llave in vistos:
            raise FormatoInesperado(f"fila {i}: periodo repetido {llave}")
        vistos.add(llave)
        out.append(
            Valor(
                codigo_variable=fila["Código Variable Dinámica"].strip(),
                indicador=fila["Indicador"].strip(),
                segmento=fila["Segmento"].strip(),
                periodicidad=per,
                periodo=periodo,
                fecha_fuente=f,
                medida=fila["Medida"],
                valor=float(fila["Valor"]),
                fecha_carga_fuente=date.fromisoformat(fila["Carga"]),
            )
        )
    if not out:
        raise FormatoInesperado(f"{ruta.name}: sin filas")
    return out
