"""Genera los PDF de entrega con Matplotlib, sin dependencias adicionales."""
from pathlib import Path
import re
import textwrap

import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.backends.backend_pdf import PdfPages

ROOT = Path(__file__).resolve().parents[1]


def pdf_documentos(destino, fuentes):
    with PdfPages(ROOT / destino) as pdf:
        numero = 0
        for fuente in fuentes:
            contenido = (ROOT / fuente).read_text(encoding="utf-8")
            lineas = []
            for linea in contenido.splitlines():
                if linea.startswith("```"):
                    continue
                linea = re.sub(r"\[([^]]+)\]\([^)]+\)", r"\1", linea)
                linea = linea.replace("**", "").replace("`", "")
                linea = re.sub(r"^#+\s*", "", linea)
                lineas.extend(textwrap.wrap(linea, width=94, break_long_words=True) or [""])
            for inicio in range(0, len(lineas), 49):
                numero += 1
                fig = plt.figure(figsize=(8.27, 11.69))
                fig.text(.08, .958, "FARMACONTROL · OBSERVATORIO", color="#722E3B", size=14, weight="bold")
                fig.text(.08, .915, "\n".join(lineas[inicio:inicio+49]), va="top", fontsize=9.3, linespacing=1.55)
                fig.text(.08, .035, f"Entrega académica · Diciembre 2026                                      Página {numero}", size=8)
                pdf.savefig(fig)
                if numero == 1 and destino.endswith("reporte-final.pdf"):
                    fig.savefig(ROOT / "docs" / "reporte-portada.png", dpi=110)
                plt.close(fig)


if __name__ == "__main__":
    pdf_documentos("docs/reporte-final.pdf", [
        "docs/E4/reporte_tecnico_final.md", "docs/E3/optimizacion.md",
        "docs/E4/modelo_negocio.md", "docs/ESTADO-ENTREGA.md",
    ])
    pdf_documentos("docs/guion-video.pdf", ["docs/E4/guion_pitch_y_video.md"])
