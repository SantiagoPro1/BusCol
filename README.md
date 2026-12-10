# FarmaControl Observatorio (Trusted Data Lab)

**Tablero público:** https://santiagopro1.github.io/FarmaControl/ (versión estática que se reconstruye en cada push con `tools/construir_sitio.py`). La demo en vivo de la puerta de calidad corre localmente con `presentar.bat`.

**Video de portafolio (2 min):** https://drive.google.com/file/d/1GeJcO0wluPYqkTFotTV4zrD6sO_E7BM3/view

Observatorio inteligente de **demanda farmacéutica, precios INPC, cobertura territorial y calidad operativa** en Colima, México, construido bajo la arquitectura **Obtener · Demostrar · Certificar** del Proyecto Integrador *Trusted Data Lab*.

**Equipo:** Joel Emiliano Salazar Figueroa (`@EmiSalazarrrr`) · Santiago García García (`@SantiagoPro1`)

> **Transparencia y Cero PII:** Este repositorio es 100 % reproducible sin credenciales privadas ni conexión a SQL Server de IPECOL. Combina **tres fuentes abiertas reales** (INEGI INPC mensual, clima diario Open-Meteo y establecimientos de salud de OpenStreetMap bajo ODbL 1.0) con un **simulador operativo ERP determinista** (`simulado=1`) libre de datos personales de pacientes, médicos o recetas reales.

---

## Cómo se reproduce en cualquier máquina

```powershell
python -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt

# 1. Capa Bronce (ingesta ética y bitácora)
python extractores/inegi_inpc.py
python extractores/clima_colima.py
python extractores/farmacias_osm.py
python extractores/erp_simulado.py

# 2. Pipelines E1, E2 y E3 (Bronce -> Plata -> Oro + Cuarentena)
python pipeline/e1_limpieza.py
python pipeline/e2_geoespacial.py
python pipeline/e3_optimizado.py --completo
python pipeline/publicar_dataset.py

# 3. Laboratorio Estadístico (E1 Series de tiempo, E2 Factorial, E3 PCA/MANOVA)
python laboratorio/01_series_tiempo_e1.py
python laboratorio/01b_seleccion_aic_e1.py
python laboratorio/02_experimento_factorial_e2.py
python laboratorio/02b_supuestos_3x3_e2.py
python laboratorio/03_multivariado_e3.py
python laboratorio/generar_notebooks.py   # notebooks ejecutados con tablas y gráficas

# 4. Calidad (Sello TDL) y Pruebas
python -m pytest tests -v --cov=extractores --cov=pipeline --cov-report=json:calidad/coverage.json
python calidad/sello_tdl.py --strict

# 5. Tablero público y Demo en vivo
streamlit run tablero/app.py
```

---

## Entregables por etapa (E0–E4)

| Etapa | Ficha de entrega | Relatoría y documentos clave |
|---|---|---|
| **E0 · Arranque** | [`docs/E0/ENTREGA.md`](docs/E0/ENTREGA.md) | [`docs/E0/propuesta.md`](docs/E0/propuesta.md) · [`docs/E0/entrevista.md`](docs/E0/entrevista.md) · [`calidad/objetivos.md`](calidad/objetivos.md) |
| **E1 · Datos de confianza y pronóstico** | [`docs/E1/ENTREGA.md`](docs/E1/ENTREGA.md) | [`docs/relatoria-E1.md`](docs/relatoria-E1.md) · [`calidad/plan_sqa_ieee730.md`](calidad/plan_sqa_ieee730.md) · [`laboratorio/01_series_tiempo_e1.ipynb`](laboratorio/01_series_tiempo_e1.ipynb) |
| **E2 · Experimento y auditoría** | [`docs/E2/ENTREGA.md`](docs/E2/ENTREGA.md) | [`docs/relatoria-E2.md`](docs/relatoria-E2.md) · [`docs/etica-datos.md`](docs/etica-datos.md) · [`calidad/evaluacion_iso_25010_25012.md`](calidad/evaluacion_iso_25010_25012.md) · [`docs/E2/mapa_farmacias_colima.html`](docs/E2/mapa_farmacias_colima.html) |
| **E3 · Mapa multivariado y Sello TDL** | [`docs/E3/ENTREGA.md`](docs/E3/ENTREGA.md) | [`docs/relatoria-E3.md`](docs/relatoria-E3.md) · [`docs/E3/datasheet.md`](docs/E3/datasheet.md) · [`docs/E3/optimizacion.md`](docs/E3/optimizacion.md) · [`calidad/auditoria_cruzada.md`](calidad/auditoria_cruzada.md) |
| **E4 · Demo Day y cierre** | [`docs/E4/ENTREGA.md`](docs/E4/ENTREGA.md) | [`docs/E4/reporte_inteligencia.md`](docs/E4/reporte_inteligencia.md) · [`docs/E4/reporte_tecnico_final.md`](docs/E4/reporte_tecnico_final.md) · [`docs/E4/modelo_negocio.md`](docs/E4/modelo_negocio.md) · [`docs/E4/guion_pitch_y_video.md`](docs/E4/guion_pitch_y_video.md) |

## Continuación y entrega

Ver [estado real y pasos de entrega](docs/ESTADO-ENTREGA.md), [reporte final PDF](docs/reporte-final.pdf) (fuente: [`docs/E4/reporte-final.html`](docs/E4/reporte-final.html)) y [guion para grabar](docs/E4/guion_pitch_y_video.md). El ERP WPF y este observatorio son proyectos separados: este último usa datos operativos simulados, sin conexión a la base institucional.
