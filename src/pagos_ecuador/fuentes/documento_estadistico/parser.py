"""Lector del Documento estadístico de infraestructuras de mercado financiero (PDF anual).

Perfil: docs/fuentes/bce_documento_estadistico.md. Se lee solo la tabla de pago directo
(transferencias electrónicas en tiempo real, ACH-TETR de Banred), la única serie pública
de pago directo. La tabla trae año, valor (USD millones), número de operaciones
(millones), PIB, grado de desarrollo (veces el PIB) y dos tasas de crecimiento; se guardan
valor, operaciones y grado de desarrollo tal como se publican (el PIB es de produccion
y las tasas se calculan).

El texto que acompaña la tabla en el PDF 2024 corre los años un lugar (atribuye a 2019 el
valor de 2020): se lee la tabla, no el texto.
"""

from __future__ import annotations

import re
from dataclasses import dataclass
from pathlib import Path

import pdfplumber

TITULO = re.compile(
    r"Tabla\s+\d+\.\s*Valor y n[úu]mero de operaciones de las\s+Transferencias\s+"
    r"Electr[óo]nicas en Tiempo\s+Real \(TETR\)",
    re.I,
)
# 2024 39.983,76 169,38 124.676,07 0,32 56,90% 69,48%  (2015 sin las tasas)
FILA = re.compile(
    r"^(?P<anio>(?:19|20)\d{2})\s+(?P<valor>[\d.]+,\d+)\s+(?P<ops>[\d.]+,\d+)\s+"
    r"(?P<pib>[\d.]+,\d+)\s+(?P<grado>[\d.]+,\d+)(?:\s+-?[\d.,]+%\s+-?[\d.,]+%)?\s*$"
)
FIN = re.compile(r"^Fuente:", re.I)


class FormatoInesperado(ValueError):
    pass


@dataclass(frozen=True)
class ValorAnual:
    codigo_sistema: str
    anio: int
    monto_musd: float
    operaciones_millones: float
    grado_desarrollo_veces: float
    pagina: int


def numero(texto: str) -> float:
    """Formato del BCE: punto de miles y coma decimal."""
    return float(texto.replace(".", "").replace(",", "."))


def leer_texto_paginas(ruta: Path) -> list[str]:
    with pdfplumber.open(ruta) as pdf:
        return [pg.extract_text() or "" for pg in pdf.pages]


def leer_tetr(paginas: list[str]) -> list[ValorAnual]:
    for num, texto in enumerate(paginas, start=1):
        m = TITULO.search(texto)
        if not m:
            continue
        out: list[ValorAnual] = []
        for linea in texto[m.end():].splitlines():  # fmt: skip
            linea = linea.strip()
            if FIN.match(linea):
                break
            if f := FILA.match(linea):
                out.append(
                    ValorAnual(
                        "ACH_TETR",
                        int(f["anio"]),
                        numero(f["valor"]),
                        numero(f["ops"]),
                        numero(f["grado"]),
                        num,
                    )
                )
        if not out:
            raise FormatoInesperado(f"página {num}: tabla TETR sin filas reconocibles")
        anios = [v.anio for v in out]
        if anios != list(range(anios[0], anios[0] + len(anios))):
            raise FormatoInesperado(f"página {num}: años no consecutivos {anios}")
        return out
    raise FormatoInesperado("no se encontró la tabla de transferencias en tiempo real")


def leer(ruta: Path) -> list[ValorAnual]:
    return leer_tetr(leer_texto_paginas(ruta))
