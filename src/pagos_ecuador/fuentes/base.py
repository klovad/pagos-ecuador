"""Contrato común de una fuente (decisión G5).

Cada fuente vive en su propio paquete (`fuentes/<nombre>/`) y expone una subclase de
`Fuente`. El orquestador (orquestacion.py) solo conoce este contrato:

    descubrir()  -> qué archivos hay publicados (URL, tipo de reporte, fecha de corte)
    descargar()  -> los baja a data/raw/<fuente>/... si no están ya en disco
    cargar()     -> parsea, resuelve llaves, sube a staging y refresca el esquema pagos,
                    dentro de la transacción que abre el orquestador

Las llaves se resuelven en Python ANTES de staging, como en benchmark-bancos: un nombre de
cantón que no resuelve es un rechazo visible (staging_pagos.rechazo), no un NULL
silencioso en el esquema pagos.
"""

from __future__ import annotations

import sys
from abc import ABC, abstractmethod
from dataclasses import dataclass, field
from datetime import date
from pathlib import Path

import psycopg

from pagos_ecuador.nucleo.rechazo import Rechazo

__all__ = ["Archivo", "Fuente", "Rechazo", "ResultadoCarga"]


@dataclass(frozen=True)
class Archivo:
    """Un archivo publicado por la fuente."""

    url: str
    tipo_reporte: str  # archivo lógico dentro de la fuente, p. ej. "establecimiento"
    fecha_corte: date  # a qué fecha corresponden los datos
    destino: Path  # ruta absoluta en data/raw/


@dataclass
class ResultadoCarga:
    filas: int = 0
    cambiadas: int = 0
    rechazos: list[Rechazo] = field(default_factory=list)
    avisos: list[str] = field(default_factory=list)


class Fuente(ABC):
    nombre: str  # clave de registro y de meta_pagos.source_files.fuente
    dominio: str  # "pagos" (ref es de empresas-ecuador: aquí solo se lee)
    descripcion: str

    @abstractmethod
    def descubrir(self, en_disco: bool = False) -> list[Archivo]:
        """Publicados en la fuente o, con en_disco, los ya descargados del último corte."""

    @abstractmethod
    def descargar(self, archivos: list[Archivo]) -> list[Archivo]:
        """Devuelve los archivos que quedaron en disco."""

    @abstractmethod
    def cargar(
        self,
        conn: psycopg.Connection,
        archivos: list[Archivo],
        corrida_id: int,
        reprocesar: bool = False,
    ) -> ResultadoCarga: ...

    def refrescar(self, conn: psycopg.Connection) -> int:
        """Vuelve a pasar el staging de la fuente a consumo, sin leer archivos: corre el
        `refresco.sql` del paquete de la fuente. Lo usa `pagos-ecuador refrescar` cuando
        cambia `ref` (p. ej. empresas-ecuador extiende `ref.dim_fecha`)."""
        from pagos_ecuador.nucleo import refresco

        ruta = Path(sys.modules[type(self).__module__].__file__).parent / "refresco.sql"
        return refresco.ejecutar(conn, ruta, {"fuente": self.nombre})
