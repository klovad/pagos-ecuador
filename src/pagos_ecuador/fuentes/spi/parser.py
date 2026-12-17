"""Lector del CSV de datos que exporta Síntesis para el SPI (perfil: docs/fuentes/bce_sintesis_spi.md).

Se lee por bloques: el archivo pesa cerca de 1 GB. Las columnas de fecha repetidas (año,
mes, nombre del mes) se validan contra `Fecha` y se descartan.
"""

from __future__ import annotations

from collections.abc import Iterator
from pathlib import Path

import pandas as pd

BLOQUE = 500_000

# Encabezado exacto por reporte (el orden importa: se valida tal cual).
ENCABEZADOS = {
    "ordenante": [
        "Año", "ORDENADAS", "Grupo Sector Entidad Ordenante", "Sector Entidad Ordenante",
        "Mes Numerico", "Nombre Mes", "Mes", "Valor", "No. Registros", "Codigo Ifi",
        "Nombre Estado Final", "Fecha", "Cta Cte Ben",
    ],
    "beneficiario": [
        "Año", "ORDENADAS", "Mes Numerico", "Nombre Mes", "Mes", "Valor",
        "Sector Entidad Beneficiario", "No. Registros", "Clasificación Sector Beneficiario",
        "Cta Cte Ben", "Codigo Ifi", "Nombre Estado Final", "Fecha",
    ],
}  # fmt: skip
RENOMBRE = {
    "Año": "anio",
    "ORDENADAS": "ordenadas",
    "Grupo Sector Entidad Ordenante": "grupo_sector_ordenante",
    "Sector Entidad Ordenante": "sector_ordenante",
    "Mes Numerico": "mes_num",
    "Nombre Mes": "nombre_mes",
    "Mes": "mes",
    "Valor": "valor",
    "No. Registros": "operaciones_n",
    "Codigo Ifi": "estado_codigo",
    "Nombre Estado Final": "estado_nombre",
    "Fecha": "fecha",
    "Cta Cte Ben": "cuenta_bce_beneficiaria",
    "Sector Entidad Beneficiario": "sector_beneficiario",
    "Clasificación Sector Beneficiario": "clasificacion_sector_beneficiario",
}
ORDENADAS = {"LIQUIDADAS", ""}
COMUNES = ["fecha", "estado_codigo", "estado_nombre", "ordenadas",
           "cuenta_bce_beneficiaria", "monto_usd", "operaciones_n"]  # fmt: skip
COLUMNAS_SALIDA = {
    "ordenante": ["grupo_sector_ordenante", "sector_ordenante", *COMUNES],
    "beneficiario": [
        "sector_beneficiario",
        "clasificacion_sector_beneficiario",
        *COMUNES,
    ],
}
TEXTO = ["estado_nombre", "nombre_mes", "grupo_sector_ordenante", "sector_ordenante",
         "sector_beneficiario", "clasificacion_sector_beneficiario"]  # fmt: skip


class FormatoInesperado(ValueError):
    pass


def _validar_bloque(df: pd.DataFrame, desde: int) -> None:
    for col in df.columns:
        malas = df[col].str.contains("�", regex=False)
        if malas.any():
            raise FormatoInesperado(
                f"fila {desde + int(malas.idxmax())}: U+FFFD en {col}"
            )
    if not df["fecha"].str.fullmatch(r"\d{4}/\d{2}/\d{2} 00:00:00").all():
        raise FormatoInesperado(f"filas {desde}+: fecha con formato inesperado")
    if (df["anio"] != df["fecha"].str[:4]).any() or (
        df["mes_num"] != df["fecha"].str[5:7]
    ).any():
        raise FormatoInesperado(f"filas {desde}+: año o mes no coinciden con Fecha")
    if not df["ordenadas"].isin(ORDENADAS).all():
        raise FormatoInesperado(f"filas {desde}+: ORDENADAS fuera de {ORDENADAS}")
    if not df["estado_codigo"].str.fullmatch(r"\d+").all():
        raise FormatoInesperado(f"filas {desde}+: Codigo Ifi no numérico")
    if not df["cuenta_bce_beneficiaria"].str.fullmatch(r"\d*").all():
        raise FormatoInesperado(f"filas {desde}+: cuenta beneficiaria no numérica")


def leer(ruta: Path, reporte: str) -> Iterator[pd.DataFrame]:
    """Bloques con COLUMNAS_SALIDA[reporte] (ordenante o beneficiario), tipados. Falla ante cualquier formato inesperado."""
    esperado = ENCABEZADOS[reporte]
    encabezado = pd.read_csv(ruta, nrows=0, encoding="utf-8").columns.tolist()
    if encabezado != esperado:
        raise FormatoInesperado(f"{ruta.name}: encabezado {encabezado}")
    desde = 1
    for df in pd.read_csv(ruta, dtype=str, keep_default_na=False, chunksize=BLOQUE,
                          encoding="utf-8"):  # fmt: skip
        df = df.rename(columns=RENOMBRE)
        for col in TEXTO:
            if col in df:
                df[col] = df[col].str.strip()
        _validar_bloque(df, desde)
        df["fecha"] = pd.to_datetime(df["fecha"].str[:10], format="%Y/%m/%d").dt.date
        df["monto_usd"] = pd.to_numeric(df["valor"].str.replace(",", ".", regex=False),
                                        errors="raise")  # fmt: skip
        df["operaciones_n"] = pd.to_numeric(df["operaciones_n"], errors="raise").astype(
            "int64"
        )
        df["estado_codigo"] = df["estado_codigo"].astype("int64")
        yield df[COLUMNAS_SALIDA[reporte]]
        desde += len(df)
