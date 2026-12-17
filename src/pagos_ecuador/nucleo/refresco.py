"""Ejecuta un `refresco.sql`: staging → esquema pagos.

Convención (igual que empresas-ecuador): sentencias separadas por ";" seguido de una línea
en blanco. Corre dentro de la transacción que abre el orquestador, así que si una regla de
calidad ERROR falla después, todo se revierte.
"""

from __future__ import annotations

import logging
from pathlib import Path

import psycopg

log = logging.getLogger(__name__)


def sentencias(ruta: Path) -> list[str]:
    # Normaliza fin de línea: con core.autocrlf el archivo puede llegar con CRLF.
    texto = ruta.read_text(encoding="utf-8").replace("\r\n", "\n")
    partes = [p.strip() for p in texto.split(";\n\n")]
    return [p.rstrip(";") for p in partes if p and not all(
        linea.strip().startswith("--") or not linea.strip() for linea in p.splitlines())]  # fmt: skip


def ejecutar(conn: psycopg.Connection, ruta: Path, params: dict | None = None) -> int:
    """Corre cada sentencia; `params` (p. ej. {"fuente": "indicadores_pagos"}) se pasa a todas como
    parámetros con nombre (`%(fuente)s`)."""
    total = 0
    etiqueta = (params or {}).get("fuente", ruta.parent.name)
    for sql in sentencias(ruta):
        cur = conn.execute(sql, params) if params else conn.execute(sql)
        n = cur.rowcount if cur.rowcount and cur.rowcount > 0 else 0
        total += n
        primera = next(
            linea
            for linea in sql.splitlines()
            if linea.strip() and not linea.strip().startswith("--")
        )
        log.info("%s: %d filas — %s", etiqueta, n, primera.strip()[:90])
    return total
