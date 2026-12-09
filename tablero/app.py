"""Observatorio Público — FarmaControl Observatorio (Trusted Data Lab).

Tablero Streamlit conectado a Capa Oro y resultados del Laboratorio Estadístico.
Incluye vista del Sello TDL, pronóstico E1, experimento E2, mapa multivariado E3,
mapa geoespacial Colima y simulador de Demo en Vivo (puerta de calidad + cuarentena).
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

import pandas as pd
import streamlit as st
import streamlit.components.v1 as components

RAIZ = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(RAIZ / "pipeline"))
sys.path.insert(0, str(RAIZ / "calidad"))

st.set_page_config(
    page_title="FarmaControl Observatorio · Trusted Data Lab",
    page_icon="💊",
    layout="wide",
)


def _cargar_json(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8")) if path.exists() else {}


def main() -> None:
    sello = _cargar_json(RAIZ / "calidad" / "sello_tdl_evidencia.json")
    e1_limp = _cargar_json(RAIZ / "data" / "oro" / "e1_limpieza_reporte.json")
    e1_ts = _cargar_json(RAIZ / "laboratorio" / "resultados" / "e1_series_tiempo.json")
    e2_exp = _cargar_json(RAIZ / "laboratorio" / "resultados" / "e2_experimento.json")
    e3_mv = _cargar_json(RAIZ / "laboratorio" / "resultados" / "e3_multivariado.json")

    st.title("💊 FarmaControl Observatorio")
    st.caption(
        "Trusted Data Lab · Colima, México · Fuentes abiertas reales (INEGI INPC, Open-Meteo, OpenStreetMap ODbL) "
        "+ Operación ERP simulada (`simulado=1`, Cero PII)."
    )

    if sello.get("sello_tdl_otorgado"):
        st.success("✅ **SELLO TDL OTORGADO** — Disponibilidad ≥ 95%, Completitud Capa Oro ≥ 95%, 0 Secretos, 0 Hallazgos Críticos Abiertos, Reproducible sin credenciales.")
    else:
        st.warning("⚠️ Sello TDL pendiente de verificación.")

    c1, c2, c3, c4 = st.columns(4)
    c1.metric("Periodos históricos", f"{e1_limp.get('periodos_mensuales', 47)} meses", "2023-01 a 2026-11")
    c2.metric("Modelo ganador E1", e1_ts.get("modelo_ganador", "SARIMA"), f"MAPE {e1_ts.get('comparativa_modelos_prueba_6m', {}).get(e1_ts.get('modelo_ganador', ''), {}).get('MAPE_pct', 0)}%")
    c3.metric("Mejora factorial E2", f"-{e2_exp.get('diseno_2k3', {}).get('mejora_vs_peor_pct', 0)}%", f"{e2_exp.get('diseno_2k3', {}).get('combinacion_optima', {}).get('tiempo_medio_ms', 0)} ms")
    c4.metric("Varianza PCA (CP1+CP2)", f"{(e3_mv.get('pca', {}).get('varianza_acumulada_pct', [0, 0])[1])}%", "MANOVA p < 0.001")

    tab1, tab2, tab3, tab4, tab5 = st.tabs([
        "1. Pronóstico (E1)",
        "2. Experimento & Mapa (E2)",
        "3. Mapa Multivariado (E3)",
        "4. Calidad & Sello TDL",
        "5. Demo en Vivo (Puerta de Calidad)",
    ])

    with tab1:
        st.subheader("¿Cómo sabemos qué viene? — Pronóstico a 6 meses (E1)")
        st.info(e1_ts.get("interpretacion_cliente", "Pronóstico generado desde Capa Oro."))
        col_a, col_b = st.columns([2, 1])
        img_fc = RAIZ / "laboratorio" / "resultados" / "e1_pronostico.png"
        if img_fc.exists():
            col_a.image(str(img_fc), caption="Histórico (47 meses reales/simulados) y pronóstico con banda de 95%")
        fc_csv = RAIZ / "laboratorio" / "resultados" / "e1_pronostico_serie.csv"
        if fc_csv.exists():
            df_fc = pd.read_csv(fc_csv)
            col_b.markdown("**Próximos 6 meses proyectados**")
            col_b.dataframe(df_fc[df_fc["tipo"] == "Pronostico"][["periodo", "piezas_dispensadas", "ic_95_inf", "ic_95_sup"]], hide_index=True)

        st.markdown("**Comparativa de modelos sobre los últimos 6 meses de prueba (gana menor error):**")
        comp_df = pd.DataFrame(e1_ts.get("comparativa_modelos_prueba_6m", {})).T.reset_index().rename(columns={"index": "Modelo"})
        st.dataframe(comp_df, hide_index=True, width="stretch")

    with tab2:
        st.subheader("Fuente Especializada Geoespacial (OSM) y Experimento Factorial 2³")
        cob_csv = RAIZ / "data" / "oro" / "cobertura_farmacias_colima.csv"
        if cob_csv.exists():
            st.markdown("**Cobertura de farmacias y unidades médicas en Colima (OpenStreetMap ODbL 1.0, radio 1 km en EPSG:6369):**")
            st.dataframe(pd.read_csv(cob_csv), hide_index=True, width="stretch")

        mapa_html = RAIZ / "docs" / "E2" / "mapa_farmacias_colima.html"
        if mapa_html.exists():
            components.html(mapa_html.read_text(encoding="utf-8"), height=460, scrolling=True)

        img_e2 = RAIZ / "laboratorio" / "resultados" / "e2_experimento_interaccion.png"
        if img_e2.exists():
            st.image(str(img_e2), caption="Diseño factorial 2³ sobre el propio pipeline (efectos principales e interacción)")

    with tab3:
        st.subheader("¿Qué perfiles existen? — Mapa de Componentes Principales y MANOVA (E3)")
        st.write(
            "En vez de mirar una variable aislada, **CP1 (Volumen y Valor)** y **CP2 (Presión de Desabasto, Tiempo e INPC)** "
            "permiten ubicar en un solo plano qué municipios y grupos terapéuticos sufren más presión operativa."
        )
        img_pca = RAIZ / "laboratorio" / "resultados" / "e3_pca_biplot.png"
        if img_pca.exists():
            st.image(str(img_pca), caption="Sedimentación y Biplot PCA")
        perfiles_csv = RAIZ / "laboratorio" / "resultados" / "e3_perfiles_pca.csv"
        if perfiles_csv.exists():
            st.markdown("**Perfiles promedio por municipio y grupo terapéutico:**")
            st.dataframe(pd.read_csv(perfiles_csv), hide_index=True, width="stretch")

    with tab4:
        st.subheader("¿Por qué confiar en el sistema? — Evidencia del Sello TDL")
        crit_rows = [
            {"Criterio": k, "Valor medido": str(v["valor"]), "Umbral mínimo": v["umbral"], "Estado": "✅ Cumple" if v["cumple"] else "❌ Falla"}
            for k, v in sello.get("criterios", {}).items()
        ]
        st.dataframe(pd.DataFrame(crit_rows), hide_index=True, width="stretch")
        bitacora = RAIZ / "data" / "bronce" / "bitacora.csv"
        if bitacora.exists():
            st.markdown("**Bitácora reciente de capturas en Capa Bronce:**")
            st.dataframe(pd.read_csv(bitacora).tail(10), hide_index=True, width="stretch")

    with tab5:
        st.subheader("Demo en Vivo: Ingesta → Puerta de Calidad → Cuarentena → Capa Oro")
        st.write(
            "Presiona el botón para simular un lote diario mixto (un registro válido y un registro corrupto con "
            "`piezas_dispensadas > piezas_prescritas`), ejecutar `e3_optimizado.py` y verificar la cuarentena y actualización en Oro."
        )
        if st.button("▶ Ejecutar flujo completo en vivo (prueba controlada)", type="primary"):
            import shutil
            import tempfile
            import e3_optimizado as e3

            with tempfile.TemporaryDirectory() as td:
                tmp = Path(td)
                for sub in ("data/bronce/farmacias_osm", "data/bronce/erp_simulado/diario"):
                    shutil.copytree(RAIZ / sub, tmp / sub)
                ultimo = sorted((tmp / "data/bronce/erp_simulado/diario").glob("*.csv"))[-1]
                lineas = ultimo.read_text(encoding="utf-8").splitlines()
                # Inyectar 1 fila inválida (dispensadas > prescritas) para demostrar cuarentena
                partes = lineas[1].split(",")
                partes[7] = str(int(partes[6]) + 99)
                lineas.append(",".join(partes))
                ultimo.write_text("\n".join(lineas) + "\n", encoding="utf-8")

                res = e3.ejecutar(tmp, completo=True, silencioso=True)
                q_files = list((tmp / "data/cuarentena/diario").glob("*.csv"))
                st.success(
                    f"Flujo completado en {res['segundos']} s: {res['erp']['filas_ventana']} filas válidas en Oro, "
                    f"{res['erp']['filas_cuarentena']} registro(s) bloqueado(s) en cuarentena."
                )
                if q_files:
                    st.markdown("**Registro aislado en cuarentena con motivo explícito:**")
                    st.dataframe(pd.read_csv(q_files[0]), hide_index=True, width="stretch")
                st.markdown("**Capa Oro actualizada (muestra):**")
                st.dataframe(pd.read_csv(tmp / "data/oro/factores_desabasto_oro.csv").head(8), hide_index=True, width="stretch")


if __name__ == "__main__":
    main()
