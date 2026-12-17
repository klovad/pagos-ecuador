"""Exportación de documentos públicos de Síntesis (SAP BusinessObjects del BCE).

Perfil: docs/fuentes/bce_sintesis_spi.md. Los visualizadores del portal del BCE abren
documentos de Web Intelligence en `sintesis.bce.fin.ec` con el usuario público del portal.
No hay descarga directa: el visor se dibuja con JavaScript. Se usa el mismo camino que una
persona: abrir el documento, Exportar → CSV → Datos (el proveedor de datos completo, no las
tablas del informe) y guardar la descarga. Playwright con Chromium headless, como el
scraper de CAPCOL en benchmark-bancos.
"""

from __future__ import annotations

import logging
import re
import time
from collections.abc import Callable
from pathlib import Path

log = logging.getLogger(__name__)

URL = ("https://sintesis.bce.fin.ec/AccesoBO/genericOpenDocument.jsp?tipo=Tab"
       "&idObjeto={id_objeto}&sInstance=Last")  # fmt: skip
ESPERA_DOCUMENTO = 180  # s hasta que el visor muestra el informe
ESPERA_DESCARGA = 1800  # s: el proveedor del SPI por sector pesa ~1 GB


class SintesisError(RuntimeError):
    pass


def _en_frames(page, buscar: Callable, timeout: float):
    """El visor anida iframes: busca el elemento visible en cualquiera."""
    fin = time.time() + timeout
    while time.time() < fin:
        for fr in page.frames:
            try:
                loc = buscar(fr)
                if loc.count() and loc.first.is_visible():
                    return loc.first
            except Exception:  # frame que se recarga mientras se busca
                continue
        time.sleep(1)
    raise SintesisError("el visor de Síntesis no mostró el elemento esperado")


def exportar_datos_csv(id_objeto: str, destino: Path) -> list[str]:
    """Exporta a `destino` el CSV de los datos del documento. Devuelve los proveedores de
    datos que mostró el diálogo (p. ej. ['SPI (3874314 Filas)'])."""
    from playwright.sync_api import sync_playwright

    destino.parent.mkdir(parents=True, exist_ok=True)
    parcial = destino.with_name(destino.name + ".part")
    with sync_playwright() as p:
        navegador = p.chromium.launch(headless=True)
        try:
            ctx = navegador.new_context(accept_downloads=True, locale="es-EC",
                                        viewport={"width": 1400, "height": 900})  # fmt: skip
            page = ctx.new_page()
            page.goto(URL.format(id_objeto=id_objeto), timeout=120_000)
            _en_frames(page, lambda fr: fr.locator("text=/Banco Central del Ecuador/"),
                       ESPERA_DOCUMENTO)  # fmt: skip
            time.sleep(3)
            _en_frames(page, lambda fr: fr.locator("[title^='Exportar']"), 60).click()
            _en_frames(page, lambda fr: fr.get_by_text("CSV", exact=True), 60).click()
            _en_frames(page, lambda fr: fr.get_by_text("Datos", exact=True), 60).click()
            time.sleep(1)
            proveedores = []
            for fr in page.frames:
                etiquetas = fr.locator("text=/\\(\\d+ Filas\\)/")
                proveedores += [etiquetas.nth(i).inner_text()
                                for i in range(etiquetas.count())]  # fmt: skip
            if len(proveedores) != 1:
                raise SintesisError(f"se esperaba un proveedor de datos: {proveedores}")
            with page.expect_download(timeout=ESPERA_DESCARGA * 1000) as dl:
                _en_frames(page, lambda fr: fr.get_by_role("button", name="Exportar"),
                           60).click()  # fmt: skip
            dl.value.save_as(parcial)
        finally:
            navegador.close()
    parcial.replace(destino)
    archivo_proveedor(destino).write_text(proveedores[0], encoding="utf-8")
    log.info("Exportado %s (%d bytes) — %s", destino.name, destino.stat().st_size,
             proveedores[0])  # fmt: skip
    return proveedores


def filas_declaradas(proveedor: str) -> int:
    """'SPI (3874314 Filas)' → 3874314."""
    m = re.search(r"\((\d+) Filas\)", proveedor)
    if not m:
        raise SintesisError(f"proveedor sin número de filas: {proveedor!r}")
    return int(m.group(1))


def archivo_proveedor(destino: Path) -> Path:
    """Junto a cada exportación se guarda el proveedor que declaró el diálogo, para
    comparar el número de filas con lo que se leyó (descarga truncada)."""
    return destino.with_name(destino.name + ".proveedor.txt")


def filas_esperadas(destino: Path) -> int | None:
    ruta = archivo_proveedor(destino)
    return filas_declaradas(ruta.read_text(encoding="utf-8")) if ruta.exists() else None
