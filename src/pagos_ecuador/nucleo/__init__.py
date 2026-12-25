"""Utilidades de las fuentes de este repositorio.

Lo común a todos los repositorios viene del paquete `nucleo_ecuador`; aquí queda lo propio:
la exportación de Síntesis.
"""

from nucleo_ecuador import descarga, refresco
from nucleo_ecuador.meta import Meta

from pagos_ecuador.config.settings import DOMINIO

meta = Meta(DOMINIO)

__all__ = ["descarga", "meta", "refresco"]
