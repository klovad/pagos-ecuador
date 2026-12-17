"""BCE Síntesis: SPI diario por sector ordenante y por sector beneficiario.

Perfil: docs/fuentes/bce_sintesis_spi.md. Dos documentos de Web Intelligence que se
exportan por la UI pública (nucleo/sintesis.py). Cada exportación es la serie completa
desde 2002; se guarda en data/raw/spi/<AAAA-MM-DD>/ con la fecha de la exportación. Un
archivo del mismo día no se vuelve a exportar.
"""

from __future__ import annotations

import logging
from datetime import date
from pathlib import Path

import psycopg

from pagos_ecuador.config.settings import RAW_DIR
from pagos_ecuador.fuentes.base import Archivo, Fuente, ResultadoCarga
from pagos_ecuador.fuentes.spi import parser as p
from pagos_ecuador.nucleo import meta, sintesis
from pagos_ecuador.nucleo.carga import upsert_via_temp

log = logging.getLogger(__name__)

CARPETA = RAW_DIR / "spi"
DOCUMENTOS = {
    # reporte: (CUID del documento en Síntesis, archivo)
    "ordenante": ("FkupAVw4jQkASi8AAEB5gtJCABshh3hV", "spi_publico_privado.csv"),
    "beneficiario": ("FpJjAVyGlQEASi8AAEDp8NBCABshh3hV", "spi_sector_beneficiario.csv"),
}
TABLA = {"ordenante": "spi_ordenante_dia", "beneficiario": "spi_beneficiario_dia"}
SECTOR = {"ordenante": "sector_ordenante", "beneficiario": "sector_beneficiario"}


def guardar_staging(conn: psycopg.Connection, reporte: str, ruta: Path, source_file: str,
                    fecha_publicacion: date) -> tuple[int, int, date]:  # fmt: skip
    """Sube el CSV completo. Devuelve (filas, nuevas o cambiadas, última fecha)."""
    bloques = list(p.leer(ruta, reporte))  # valida todo el archivo antes de escribir
    cols = p.COLUMNAS_SALIDA[reporte]
    llave = ["fecha", SECTOR[reporte], "estado_codigo", "cuenta_bce_beneficiaria"]
    cdc = [c for c in cols if c not in llave]
    filas = sum(len(b) for b in bloques)
    esperadas = sintesis.filas_esperadas(ruta)
    if esperadas is not None and esperadas != filas:
        raise p.FormatoInesperado(
            f"{ruta.name}: Síntesis declaró {esperadas} filas y se leyeron {filas}"
        )
    ultima = max(b["fecha"].max() for b in bloques)

    def generar():
        for b in bloques:
            yield from (
                (*fila, fecha_publicacion, source_file)
                for fila in b.itertuples(index=False, name=None)
            )

    _, cambiadas = upsert_via_temp(conn, "staging_pagos", TABLA[reporte],
                                   [*cols, "fecha_publicacion", "source_file"], llave,
                                   cdc, generar())  # fmt: skip
    return filas, cambiadas, ultima


class Spi(Fuente):
    nombre = "spi"
    dominio = "pagos"
    descripcion = (
        "BCE Síntesis: SPI diario por sector ordenante y beneficiario, desde 2002"
    )

    def descubrir(self, en_disco: bool = False) -> list[Archivo]:
        out = []
        if en_disco:
            cortes = sorted(d for d in CARPETA.glob("????-??-??") if d.is_dir())
            for d in reversed(cortes):
                if all((d / arch).exists() for _, arch in DOCUMENTOS.values()):
                    return [Archivo("", rep, date.fromisoformat(d.name), d / arch)
                            for rep, (_, arch) in DOCUMENTOS.items()]  # fmt: skip
            return out
        hoy = date.today()
        for rep, (cuid, arch) in DOCUMENTOS.items():
            out.append(Archivo(cuid, rep, hoy, CARPETA / hoy.isoformat() / arch))
        return out

    def descargar(self, archivos: list[Archivo]) -> list[Archivo]:
        for a in archivos:
            if not a.destino.exists():
                sintesis.exportar_datos_csv(a.url, a.destino)
        return [a for a in archivos if a.destino.exists()]

    def cargar(self, conn: psycopg.Connection, archivos: list[Archivo], corrida_id: int,
               reprocesar: bool = False) -> ResultadoCarga:  # fmt: skip
        res = ResultadoCarga()
        cargado = False
        for a in sorted(archivos, key=lambda a: a.tipo_reporte != "ordenante"):
            source_file = meta.ruta_relativa(a.destino)
            sha = meta.sha256_archivo(a.destino)
            if not reprocesar and meta.ya_cargado(conn, source_file, sha):
                log.info("%s ya cargado, se omite", source_file)
                continue
            filas, cambiadas, ultima = guardar_staging(conn, a.tipo_reporte, a.destino,
                                                       source_file, a.fecha_corte)  # fmt: skip
            meta.registrar_archivo(conn, source_file, sha, self.nombre, a.tipo_reporte,
                                   ultima, filas, corrida_id)  # fmt: skip
            res.filas += filas
            res.cambiadas += cambiadas
            res.avisos.append(f"{a.tipo_reporte}: datos hasta {ultima}")
            cargado = True
        if cargado or reprocesar:
            self.refrescar(conn)
        return res
