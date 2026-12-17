"""Registro de fuentes. Agregar una fuente = crear `fuentes/<nombre>/` con una subclase
de `Fuente` y registrarla aquí. El orden de FUENTES es el orden de `actualizar`.

Las fuentes planificadas, con su prioridad, están en docs/fuentes_datos.md.
"""

from pagos_ecuador.fuentes.base import Archivo, Fuente
from pagos_ecuador.fuentes.cce import Cce
from pagos_ecuador.fuentes.documento_estadistico import DocumentoEstadistico
from pagos_ecuador.fuentes.indicadores_pagos import IndicadoresPagos
from pagos_ecuador.fuentes.spi import Spi

FUENTES: dict[str, type[Fuente]] = {
    IndicadoresPagos.nombre: IndicadoresPagos,
    DocumentoEstadistico.nombre: DocumentoEstadistico,
    Spi.nombre: Spi,
    Cce.nombre: Cce,
}

__all__ = ["Archivo", "Fuente", "FUENTES"]
