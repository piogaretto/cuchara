"""Arma lib/l10n/es_tu.dart: los textos de la interfaz que cambian al pasar de
vos a tú. Toma los textos de lib/l10n/pt.dart, que los tiene todos.

Uso: python3 tool/generar_tuteo.py
"""
import re
from pathlib import Path

from tuteo import a_tu

RAIZ = Path(__file__).resolve().parent.parent
_LITERAL = r"'(?:[^'\\]|\\.)*'|\"(?:[^\"\\]|\\.)*\""

textos = re.findall(rf"^  ({_LITERAL})\s*:", (RAIZ / "lib/l10n/pt.dart").read_text(), re.M)
lineas = []
for t in textos:
    nuevo = a_tu(t)
    if nuevo != t:
        lineas.append(f"  {t}: {nuevo},\n")
(RAIZ / "lib/l10n/es_tu.dart").write_text(
    "/// Los textos de la interfaz que cambian donde no se vosea (Chile). Lo que no\n"
    "/// está acá se muestra como en el código.\n"
    "/// Lo genera tool/generar_tuteo.py: no editar a mano.\n"
    "const textosDeTu = <String, String>{\n" + "".join(lineas) + "};\n"
)
print(len(lineas), "textos de tú")
