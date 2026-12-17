"""BCE: indicadores de medios y sistemas de pago (perfil: docs/fuentes/bce_indicadores_pagos.md).

Un JSON de URL fija que el portal usa para sus gráficos y que el BCE reemplaza con la serie
completa. Cada corte va a data/raw/indicadores_pagos/<AAAA-MM-DD>/, con la fecha
`Last-Modified` del servidor (= fecha de publicación).
"""

from __future__ import annotations

import logging
from datetime import date

import psycopg

from pagos_ecuador.config.settings import RAW_DIR
from pagos_ecuador.fuentes.base import Archivo, Fuente, ResultadoCarga
from pagos_ecuador.fuentes.indicadores_pagos import parser as p
from pagos_ecuador.nucleo import descarga, meta
from pagos_ecuador.nucleo.carga import upsert_via_temp

log = logging.getLogger(__name__)

URL = ("https://contenido.bce.fin.ec/wp-content/uploads/ESTADISTICAS-ECONOMICAS/"
       "indicadores/datos_pagos.json")  # fmt: skip
NOMBRE = "datos_pagos.json"
CARPETA = RAW_DIR / "indicadores_pagos"


def guardar_staging(conn: psycopg.Connection, valores: list[p.Valor], source_file: str,
                    fecha_publicacion: date) -> int:  # fmt: skip
    cols = ["codigo_variable", "periodicidad", "periodo", "indicador", "segmento",
            "fecha_fuente", "medida", "valor", "fecha_carga_fuente", "fecha_publicacion",
            "source_file"]  # fmt: skip
    _, cambiadas = upsert_via_temp(
        conn, "staging_pagos", "indicador_pagos", cols,
        ["codigo_variable", "periodicidad", "periodo"],
        ["indicador", "segmento", "fecha_fuente", "medida", "valor"],
        ((v.codigo_variable, v.periodicidad, v.periodo, v.indicador, v.segmento,
          v.fecha_fuente, v.medida, v.valor, v.fecha_carga_fuente, fecha_publicacion,
          source_file) for v in valores),
    )  # fmt: skip
    return cambiadas


class IndicadoresPagos(Fuente):
    nombre = "indicadores_pagos"
    dominio = "pagos"
    descripcion = "BCE indicadores de sistemas de pago: montos mensuales y razón al PIB"

    def descubrir(self, en_disco: bool = False) -> list[Archivo]:
        if en_disco:
            rutas = sorted(CARPETA.glob(f"????-??-??/{NOMBRE}"))
            if not rutas:
                return []
            r = rutas[-1]
            return [Archivo(URL, "indicadores", date.fromisoformat(r.parent.name), r)]
        fecha = descarga.last_modified(URL)
        return [
            Archivo(URL, "indicadores", fecha, CARPETA / fecha.isoformat() / NOMBRE)
        ]

    def descargar(self, archivos: list[Archivo]) -> list[Archivo]:
        for a in archivos:
            descarga.bajar(a.url, a.destino)
        return [a for a in archivos if a.destino.exists()]

    def cargar(self, conn: psycopg.Connection, archivos: list[Archivo], corrida_id: int,
               reprocesar: bool = False) -> ResultadoCarga:  # fmt: skip
        res = ResultadoCarga()
        cargado = False
        for a in archivos:
            source_file = meta.ruta_relativa(a.destino)
            sha = meta.sha256_archivo(a.destino)
            if not reprocesar and meta.ya_cargado(conn, source_file, sha):
                log.info("%s ya cargado, se omite", source_file)
                continue
            valores = p.leer(a.destino)
            res.cambiadas += guardar_staging(conn, valores, source_file, a.fecha_corte)
            corte = max(v.periodo for v in valores if v.periodicidad == "MENSUAL")
            meta.registrar_archivo(conn, source_file, sha, self.nombre, a.tipo_reporte,
                                   _fin_de_mes(corte), len(valores), corrida_id)  # fmt: skip
            res.filas += len(valores)
            cargado = True
        if cargado or reprocesar:
            self.refrescar(conn)
        return res


def _fin_de_mes(d: date) -> date:
    siguiente = date(d.year + d.month // 12, d.month % 12 + 1, 1)
    return date.fromordinal(siguiente.toordinal() - 1)
