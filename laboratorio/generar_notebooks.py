"""Genera los tres notebooks reproducibles del Laboratorio Estadístico (E1, E2, E3) con nbformat."""
from __future__ import annotations

import json
from pathlib import Path

import nbformat as nbf

RAIZ = Path(__file__).resolve().parent.parent


def _crear_notebook(titulo: str, descripcion: str, script_name: str, json_result_path: Path, destino: Path) -> None:
    nb = nbf.v4.new_notebook()
    res = json.loads(json_result_path.read_text(encoding="utf-8")) if json_result_path.exists() else {}
    nb.cells = [
        nbf.v4.new_markdown_cell(f"# {titulo}\n\n{descripcion}\n\n> Proyecto **FarmaControl Observatorio** (Trusted Data Lab · Cero PII · Fuentes abiertas + operación ERP `simulado=1`)."),
        nbf.v4.new_code_cell(
            "from pathlib import Path\n"
            "import importlib\n"
            "import json\n"
            "import sys\n"
            "RAIZ = Path.cwd().parent if Path.cwd().name == 'laboratorio' else Path.cwd()\n"
            "sys.path.insert(0, str(RAIZ / 'laboratorio'))\n"
            f"analisis = importlib.import_module('{script_name.replace('.py', '')}')\n"
            "resultado = analisis.ejecutar(RAIZ)\n"
            "print(json.dumps(resultado, indent=2, ensure_ascii=False)[:1500])"
        ),
        nbf.v4.new_markdown_cell(f"## Resultados ejecutados más recientes\n\n```json\n{json.dumps(res, indent=2, ensure_ascii=False)[:2500]}\n```"),
    ]
    nbf.write(nb, destino)


def main() -> None:
    lab = RAIZ / "laboratorio"
    res = lab / "resultados"
    _crear_notebook(
        "E1 · Series de tiempo y pronóstico de demanda farmacéutica",
        "Descomposición aditiva vs multiplicativa, prueba Dickey-Fuller aumentada, ACF/PACF, comparativa de 4 modelos (SES, Holt, Holt-Winters, SARIMA) y prueba de residuos Ljung-Box.",
        "01_series_tiempo_e1.py",
        res / "e1_series_tiempo.json",
        lab / "01_series_tiempo_e1.ipynb",
    )
    _crear_notebook(
        "E2 · Experimento factorial 2³ y 3×3 sobre el pipeline de datos",
        "Diseño 2³ aleatorizado con 3 réplicas, diseño 3×3 con ANOVA de interacción, matriz 2⁴ vs 2⁴⁻¹ fraccionado con alias, supuestos (Shapiro-Wilk y Levene) y corrida de confirmación.",
        "02_experimento_factorial_e2.py",
        res / "e2_experimento.json",
        lab / "02_experimento_factorial_e2.ipynb",
    )
    _crear_notebook(
        "E3 · Análisis multivariado: Henze-Zirkler, PCA y MANOVA",
        "Matriz multivariada de 6 variables, Q-Q de distancias de Mahalanobis, estandarización, sedimentación, biplot PCA con nombres de negocio y MANOVA (Wilks y Pillai).",
        "03_multivariado_e3.py",
        res / "e3_multivariado.json",
        lab / "03_multivariado_e3.ipynb",
    )
    print("Notebooks generados: 3")


if __name__ == "__main__":
    main()
