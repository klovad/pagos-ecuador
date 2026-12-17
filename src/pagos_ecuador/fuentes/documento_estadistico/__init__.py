"""BCE: Documento estadístico de infraestructuras de mercado financiero (PDF anual).

Perfil: docs/fuentes/bce_documento_estadistico.md. El BCE lo publica una vez al año como
`documentos/Administracion/snp-DEIMP<AAAA>.pdf` (el primero con ese nombre es 2024; los
anteriores tienen otros nombres y no traen la serie completa). Se prueba desde 2024 hasta el
año en curso y se cargan todos los que existan: cada uno repite la serie desde 2015, y en
consumo gana el documento más reciente.
"""

from __future__ import annotations

import logging
from datetime import date

import psycopg

from pagos_ecuador.config.settings import RAW_DIR
from pagos_ecuador.fuentes.base import Archivo, Fuente, ResultadoCarga
from pagos_ecuador.fuentes.documento_estadistico import parser as p
from pagos_ecuador.nucleo import descarga, meta
from pagos_ecuador.nucleo.carga import upsert_via_temp

log = logging.getLogger(__name__)

URL = "https://contenido.bce.fin.ec/documentos/Administracion/snp-DEIMP{anio}.pdf"
PRIMER_ANIO = 2024
CARPETA = RAW_DIR / "documento_estadistico"


def guardar_staging(conn: psycopg.Connection, valores: list[p.ValorAnual], documento: int,
                    source_file: str, fecha_publicacion: date) -> int:  # fmt: skip
    cols = ["documento_anio", "codigo_sistema", "anio", "monto_musd", "operaciones_millones",
            "grado_desarrollo_veces", "pagina", "fecha_publicacion", "source_file"]  # fmt: skip
    _, cambiadas = upsert_via_temp(
        conn, "staging_pagos", "sistema_pago_anual", cols,
        ["documento_anio", "codigo_sistema", "anio"],
        ["monto_musd", "operaciones_millones", "grado_desarrollo_veces", "pagina"],
        ((documento, v.codigo_sistema, v.anio, v.monto_musd, v.operaciones_millones,
          v.grado_desarrollo_veces, v.pagina, fecha_publicacion, source_file)
         for v in valores),
    )  # fmt: skip
    return cambiadas


class DocumentoEstadistico(Fuente):
    nombre = "documento_estadistico"
    dominio = "pagos"
    descripcion = "BCE documento anual de infraestructuras de pago: pago directo (TETR)"

    def descubrir(self, en_disco: bool = False) -> list[Archivo]:
        out = []
        if en_disco:
            for r in sorted(CARPETA.glob("????-??-??/snp-DEIMP????.pdf")):
                out.append(
                    Archivo("", r.stem[-4:], date.fromisoformat(r.parent.name), r)
                )
            return out
        for anio in range(PRIMER_ANIO, date.today().year + 1):
            url = URL.format(anio=anio)
            if not descarga.existe(url):
                continue
            fecha = descarga.last_modified(url)
            destino = CARPETA / fecha.isoformat() / f"snp-DEIMP{anio}.pdf"
            out.append(Archivo(url, str(anio), fecha, destino))
        return out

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
            res.cambiadas += guardar_staging(conn, valores, int(a.tipo_reporte),
                                             source_file, a.fecha_corte)  # fmt: skip
            corte = date(max(v.anio for v in valores), 12, 31)
            meta.registrar_archivo(conn, source_file, sha, self.nombre, a.tipo_reporte,
                                   corte, len(valores), corrida_id)  # fmt: skip
            res.filas += len(valores)
            cargado = True
        if cargado or reprocesar:
            self.refrescar(conn)
        return res
