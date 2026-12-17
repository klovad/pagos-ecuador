"""Fila que no se pudo resolver y va a staging_pagos.rechazo (contrato §5).

Vive en `nucleo` (y `fuentes.base` lo reexporta) para que los parsers no importen
el paquete `fuentes`, que registra las fuentes al importarse.
"""

from dataclasses import dataclass


@dataclass
class Rechazo:
    source_file: str
    fila_num: int
    motivo: str
    detalle: str
    fila: dict
    tipo_reporte: str = ""
