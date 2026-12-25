"""Línea de comandos: `uv run pagos-ecuador <etapa>` (etapas en nucleo_ecuador.cli)."""

import sys

from nucleo_ecuador.cli import crear_main

from pagos_ecuador.config.settings import DOMINIO
from pagos_ecuador.fuentes import FUENTES

main = crear_main(DOMINIO, FUENTES)

if __name__ == "__main__":
    sys.exit(main())
