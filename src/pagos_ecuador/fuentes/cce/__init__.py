"""BCE Síntesis: Cámara de Compensación Especializada (CCE), montos mensuales desde 2008.

Perfil: docs/fuentes/bce_sintesis_spi.md (sección CCE). La CCE liquida pago directo y otros
medios de pago distintos del cheque: su monto no es el de pago directo (2024: 19.689 musd
contra 39.984 de la ACH-TETR) y no se rotula como tal (G7).
"""

from __future__ import annotations

import logging
from datetime import date
from pathlib import Path

import pandas as pd
import psycopg

from pagos_ecuador.config.settings import RAW_DIR
from pagos_ecuador.fuentes.base import Archivo, Fuente, ResultadoCarga
from pagos_ecuador.nucleo import meta, sintesis
from pagos_ecuador.nucleo.carga import upsert_via_temp

log = logging.getLogger(__name__)

CUID = "Fsu8BlxwTgcASi8AAEAp49JCABshh3hV"
ARCHIVO = "cce_totales.csv"
CARPETA = RAW_DIR / "cce"
ENCABEZADO = ["Año", "Año Mes", "Mes", "Mes Corto", "Mes Completo", "Mes alfanumérico",
              "Valor Monto Ordenado Bilateral", "Valor Haber Multilateral"]  # fmt: skip


class FormatoInesperado(ValueError):
    pass


def _monto(serie: pd.Series) -> pd.Series:
    """'2675116186,82' → 2675116186.82; vacío → None (la fuente no publica ese mes)."""
    return pd.to_numeric(serie.str.replace(",", ".", regex=False).replace("", None))


def leer(ruta: Path) -> pd.DataFrame:
    df = pd.read_csv(ruta, dtype=str, keep_default_na=False, encoding="utf-8")
    if list(df.columns) != ENCABEZADO:
        raise FormatoInesperado(f"{ruta.name}: encabezado {list(df.columns)}")
    if df.apply(lambda c: c.str.contains("�", regex=False)).any().any():
        raise FormatoInesperado(f"{ruta.name}: trae U+FFFD")
    if (
        not df["Año"].str.fullmatch(r"\d{4}").all()
        or not df["Mes alfanumérico"].str.fullmatch(r"(0[1-9]|1[0-2])").all()
    ):
        raise FormatoInesperado(f"{ruta.name}: año o mes con formato inesperado")
    if (df["Mes"].astype(int) != df["Mes alfanumérico"].astype(int)).any():
        raise FormatoInesperado(f"{ruta.name}: Mes y Mes alfanumérico no coinciden")
    out = pd.DataFrame(
        {
            "periodo": [
                date(int(a), int(m), 1)
                for a, m in zip(df["Año"], df["Mes alfanumérico"])
            ],
            "monto_ordenado_bilateral_usd": _monto(
                df["Valor Monto Ordenado Bilateral"]
            ),
            "haber_multilateral_usd": _monto(df["Valor Haber Multilateral"]),
        }
    )
    if out["periodo"].duplicated().any():
        raise FormatoInesperado(f"{ruta.name}: mes repetido")
    if (
        out["monto_ordenado_bilateral_usd"].isna()
        & out["haber_multilateral_usd"].isna()
    ).any():
        raise FormatoInesperado(f"{ruta.name}: mes sin ninguna medida")
    return out


class Cce(Fuente):
    nombre = "cce"
    dominio = "pagos"
    descripcion = (
        "BCE Síntesis: Cámara de Compensación Especializada, mensual desde 2008"
    )

    def descubrir(self, en_disco: bool = False) -> list[Archivo]:
        if en_disco:
            rutas = sorted(CARPETA.glob(f"????-??-??/{ARCHIVO}"))
            return [
                Archivo("", "totales", date.fromisoformat(r.parent.name), r)
                for r in rutas[-1:]
            ]
        hoy = date.today()
        return [Archivo(CUID, "totales", hoy, CARPETA / hoy.isoformat() / ARCHIVO)]

    def descargar(self, archivos: list[Archivo]) -> list[Archivo]:
        for a in archivos:
            if not a.destino.exists():
                sintesis.exportar_datos_csv(a.url, a.destino)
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
            df = leer(a.destino)
            _, cambiadas = upsert_via_temp(
                conn, "staging_pagos", "cce_mes",
                ["periodo", "monto_ordenado_bilateral_usd", "haber_multilateral_usd",
                 "fecha_publicacion", "source_file"],
                ["periodo"], ["monto_ordenado_bilateral_usd", "haber_multilateral_usd"],
                ((*f, a.fecha_corte, source_file) for f in df.itertuples(index=False, name=None)),
            )  # fmt: skip
            ultimo = max(df["periodo"])
            meta.registrar_archivo(conn, source_file, sha, self.nombre, a.tipo_reporte,
                                   ultimo, len(df), corrida_id)  # fmt: skip
            res.filas += len(df)
            res.cambiadas += cambiadas
            cargado = True
        if cargado or reprocesar:
            self.refrescar(conn)
        return res
