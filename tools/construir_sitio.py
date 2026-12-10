"""Construye la versión pública y estática del tablero de FarmaControl (GitHub Pages).

Lee solo lo que ya produjo el pipeline (Oro, resultados del laboratorio y evidencia del
sello) y escribe _site/ con index.html, imágenes, el mapa y los datos descargables.
No calcula nada nuevo: si los datos cambian, la página cambia al reconstruirse.

Uso: python tools/construir_sitio.py
"""
from __future__ import annotations

import csv
import html
import json
import shutil
from datetime import datetime, timezone
from pathlib import Path

RAIZ = Path(__file__).resolve().parents[1]
SALIDA = RAIZ / "_site"
RES = RAIZ / "laboratorio" / "resultados"
REPO = "https://github.com/SantiagoPro1/FarmaControl"
NOMBRES_MODELO = {
    "Suavizamiento_Simple": "Suavizamiento exponencial simple",
    "Holt_Tendencia": "Holt (tendencia)",
    "Holt_Winters_Estacional": "Holt-Winters (estacional)",
    "SARIMA_111_100_12": "SARIMA(1,1,1)(1,0,0,12)",
    "SARIMA_212_100_12": "SARIMA(2,1,2)(1,0,0,12)",
}


def leer_csv(ruta: Path) -> list[dict]:
    with ruta.open(encoding="utf-8", newline="") as f:
        return list(csv.DictReader(f))


def leer_json(ruta: Path) -> dict:
    return json.loads(ruta.read_text(encoding="utf-8"))


def esc(v) -> str:
    return html.escape(str(v))


def num(v: float, dec: int = 0) -> str:
    return f"{v:,.{dec}f}"


def grafica_pronostico(filas: list[dict]) -> str:
    """SVG de la serie histórica más el pronóstico con su banda de 95 %."""
    w, h, ml, mr, mt, mb = 860, 300, 64, 16, 14, 34
    hist = [(r["periodo"], float(r["piezas_dispensadas"])) for r in filas if r["tipo"] == "Historico"]
    pron = [(r["periodo"], float(r["piezas_dispensadas"]), float(r["ic_95_inf"]), float(r["ic_95_sup"]))
            for r in filas if r["tipo"] != "Historico"]
    periodos = [p for p, _ in hist] + [p for p, *_ in pron]
    valores = [v for _, v in hist] + [x for _, v, lo, hi in pron for x in (v, lo, hi)]
    vmin, vmax = min(valores) * 0.97, max(valores) * 1.02
    n = len(periodos)

    def x(i: int) -> float:
        return ml + i * (w - ml - mr) / (n - 1)

    def y(v: float) -> float:
        return mt + (vmax - v) * (h - mt - mb) / (vmax - vmin)

    partes = [f'<svg viewBox="0 0 {w} {h}" role="img" aria-label="Pronóstico de piezas dispensadas">']
    for k in range(5):
        v = vmin + k * (vmax - vmin) / 4
        partes.append(f'<line x1="{ml}" x2="{w - mr}" y1="{y(v):.1f}" y2="{y(v):.1f}" class="rejilla"/>')
        partes.append(f'<text x="{ml - 8}" y="{y(v) + 4:.1f}" class="eje" text-anchor="end">{num(v / 1000, 0)} mil</text>')
    for i, p in enumerate(periodos):
        if p.endswith("-01"):
            partes.append(f'<text x="{x(i):.1f}" y="{h - 10}" class="eje" text-anchor="middle">{p[:4]}</text>')
    i0 = len(hist) - 1
    banda_sup = [(x(i0), y(hist[-1][1]))] + [(x(i0 + 1 + k), y(hi)) for k, (_, _, _, hi) in enumerate(pron)]
    banda_inf = [(x(i0 + 1 + k), y(lo)) for k, (_, _, lo, _) in enumerate(pron)][::-1] + [(x(i0), y(hist[-1][1]))]
    partes.append('<polygon class="banda" points="' + " ".join(f"{a:.1f},{b:.1f}" for a, b in banda_sup + banda_inf) + '"/>')
    partes.append('<polyline class="hist" points="' + " ".join(f"{x(i):.1f},{y(v):.1f}" for i, (_, v) in enumerate(hist)) + '"/>')
    linea_p = [(x(i0), y(hist[-1][1]))] + [(x(i0 + 1 + k), y(v)) for k, (_, v, _, _) in enumerate(pron)]
    partes.append('<polyline class="pron" points="' + " ".join(f"{a:.1f},{b:.1f}" for a, b in linea_p) + '"/>')
    partes.append(f'<line x1="{x(i0):.1f}" x2="{x(i0):.1f}" y1="{mt}" y2="{h - mb}" class="corte"/>')
    partes.append(f'<text x="{x(i0) - 6:.1f}" y="{mt + 12}" class="eje" text-anchor="end">histórico</text>')
    partes.append(f'<text x="{x(i0) + 6:.1f}" y="{mt + 12}" class="eje">pronóstico</text>')
    partes.append("</svg>")
    return "".join(partes)


def construir() -> Path:
    if SALIDA.exists():
        shutil.rmtree(SALIDA)
    (SALIDA / "img").mkdir(parents=True)
    (SALIDA / "datos").mkdir()

    e1 = leer_json(RES / "e1_series_tiempo.json")
    e2 = leer_json(RES / "e2_experimento.json")
    e3 = leer_json(RES / "e3_multivariado.json")
    sello = leer_json(RAIZ / "calidad" / "sello_tdl_evidencia.json")
    serie = leer_csv(RES / "e1_pronostico_serie.csv")
    cobertura = leer_csv(RAIZ / "data" / "oro" / "cobertura_farmacias_colima.csv")
    factores = leer_csv(RAIZ / "data" / "oro" / "factores_desabasto_oro.csv")
    bitacora = leer_csv(RAIZ / "data" / "bronce" / "bitacora.csv")

    for nombre in ("e2_experimento_interaccion.png", "e3_pca_biplot.png", "e1_descomposicion.png"):
        shutil.copy2(RES / nombre, SALIDA / "img" / nombre)
    shutil.copy2(RAIZ / "docs" / "E4" / "img" / "logo-farmacontrol.svg", SALIDA / "img" / "logo.svg")
    shutil.copy2(RAIZ / "docs" / "E2" / "mapa_farmacias_colima.html", SALIDA / "mapa.html")
    descargas = []
    for ruta in sorted((RAIZ / "dataset").iterdir()):
        if ruta.is_file():
            shutil.copy2(ruta, SALIDA / "datos" / ruta.name)
            descargas.append((ruta.name, ruta.stat().st_size))

    ganador = e1["modelo_ganador"]
    met = e1["comparativa_modelos_prueba_6m"][ganador]
    pron = [r for r in serie if r["tipo"] != "Historico"]
    d2 = e2["diseno_2k3"]
    opt = d2["combinacion_optima"]
    pca = e3["pca"]["varianza_acumulada_pct"][1]
    criterios = sello["criterios"]
    ok = sum(1 for r in bitacora if r["estado"] == "ok")

    # Presión de desabasto: cierres de mes con menor tasa de abasto
    cierres = sorted((r for r in factores if r["es_fin_mes"] == "1"), key=lambda r: float(r["tasa_abasto_media_pct"]))[:8]

    def semaforo(tasa: float) -> str:
        return "critico" if tasa < 88 else ("alerta" if tasa <= 94 else "optimo")

    filas_pron = "".join(
        f"<tr><td>{esc(r['periodo'])}</td><td class='n'>{num(float(r['piezas_dispensadas']))}</td>"
        f"<td class='n'>{num(float(r['ic_95_inf']))} – {num(float(r['ic_95_sup']))}</td></tr>" for r in pron)
    filas_modelos = "".join(
        f"<tr{' class=\"gana\"' if k == ganador else ''}><td>{esc(NOMBRES_MODELO.get(k, k))}</td><td class='n'>{num(v['RMSE'], 1)}</td>"
        f"<td class='n'>{v['MAPE_pct']:.2f} %</td></tr>" for k, v in e1["comparativa_modelos_prueba_6m"].items())
    filas_cierres = "".join(
        f"<tr><td>{esc(r['municipio'])}</td><td>{esc(r['grupo_terapeutico'].replace('_', ' '))}</td>"
        f"<td class='n'><span class='pill {semaforo(float(r['tasa_abasto_media_pct']))}'>{float(r['tasa_abasto_media_pct']):.1f} %</span></td>"
        f"<td class='n'>{esc(r['vales_totales'])}</td></tr>" for r in cierres)
    filas_cob = "".join(
        f"<tr><td>{esc(r['municipio'])}</td><td class='n'>{esc(r['farmacias_osm'])}</td><td class='n'>{esc(r['clinicas_hospitales_osm'])}</td>"
        f"<td class='n'>{esc(r['total_establecimientos_osm'])}</td><td class='n'>{esc(r['establecimientos_radio_1km_centro'])}</td></tr>" for r in cobertura)
    nombres_criterio = {
        "disponibilidad_captura_pct": "Disponibilidad de la captura", "completitud_oro_pct": "Completitud de Oro (ISO/IEC 25012)",
        "cobertura_pruebas_pct": "Cobertura de pruebas", "secretos_expuestos": "Secretos expuestos",
        "cero_pii_osm": "Datos personales en OSM", "hallazgos_criticos_abiertos": "Hallazgos críticos abiertos",
        "reproducibilidad_sha256": "Reproducibilidad (SHA-256)"}
    filas_sello = "".join(
        f"<tr><td>{esc(nombres_criterio.get(k, k))}</td><td>{esc(v['umbral'])}</td><td class='n'>{esc(v['valor'])}</td>"
        f"<td>{'<span class=\"pill optimo\">Cumple</span>' if v['cumple'] else '<span class=\"pill critico\">No cumple</span>'}</td></tr>"
        for k, v in criterios.items())
    filas_desc = "".join(
        f"<li><a href='datos/{esc(n)}' download>{esc(n)}</a> <span class='peso'>{t / 1024:,.1f} KB</span></li>" for n, t in descargas)
    generado = datetime.now(timezone.utc).strftime("%Y-%m-%d %H:%M UTC")

    pagina = f"""<!doctype html>
<html lang="es"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>FarmaControl Observatorio · Tablero público</title>
<link rel="icon" href="img/logo.svg">
<style>
:root{{--verde:#0E4D45;--verde2:#16685D;--oro:#B8954A;--tinta:#1E2328;--gris:#5B6470;--linea:#DCE1E4;--fondo:#F6F7F6}}
*{{box-sizing:border-box}} body{{margin:0;font-family:"Segoe UI",system-ui,Arial,sans-serif;color:var(--tinta);background:var(--fondo);line-height:1.5}}
header{{background:#fff;border-bottom:3px solid var(--verde)}} .barra{{max-width:1100px;margin:auto;padding:14px 20px;display:flex;align-items:center;justify-content:space-between;gap:16px;flex-wrap:wrap}}
header img{{height:48px}} nav a{{color:var(--verde);text-decoration:none;margin-left:16px;font-size:14px;font-weight:600}} nav a:hover{{text-decoration:underline}}
main{{max-width:1100px;margin:auto;padding:20px}}
.hero h1{{font-size:28px;margin:8px 0 4px;color:var(--verde)}} .hero p{{margin:0;color:var(--gris);max-width:760px}}
.aviso{{border-left:4px solid var(--oro);background:#FBF7EF;padding:10px 14px;margin:16px 0;font-size:14px}}
.kpis{{display:grid;grid-template-columns:repeat(auto-fit,minmax(190px,1fr));gap:12px;margin:18px 0}}
.kpi{{background:#fff;border:1px solid var(--linea);border-radius:6px;padding:14px}} .kpi b{{display:block;font-size:26px;color:var(--verde)}} .kpi span{{font-size:13px;color:var(--gris)}}
section{{background:#fff;border:1px solid var(--linea);border-radius:6px;padding:18px 20px;margin:16px 0}}
h2{{margin:0 0 4px;font-size:20px;color:var(--verde)}} .preg{{color:var(--oro);font-weight:600;font-size:13px;letter-spacing:.5px;text-transform:uppercase}}
.lectura{{background:var(--fondo);border-radius:4px;padding:8px 12px;margin:10px 0;font-size:14px}}
.dos{{display:grid;grid-template-columns:1fr 1fr;gap:18px}} @media(max-width:800px){{.dos{{grid-template-columns:1fr}}}}
table{{border-collapse:collapse;width:100%;font-size:14px;margin:6px 0}} th{{text-align:left;color:var(--gris);font-weight:600;border-bottom:2px solid var(--verde);padding:6px 8px}} td{{border-bottom:1px solid var(--linea);padding:6px 8px}} td.n,th.n{{text-align:right;white-space:nowrap}} tr.gana td{{font-weight:700;color:var(--verde)}}
.pill{{border-radius:10px;padding:1px 8px;font-size:12px;font-weight:600}} .critico{{background:#F7DEDA;color:#8A2416}} .alerta{{background:#F7EBD3;color:#7A5410}} .optimo{{background:#DCEFE9;color:var(--verde)}}
svg{{width:100%;height:auto}} .rejilla{{stroke:var(--linea)}} .eje{{font-size:11px;fill:var(--gris)}} .hist{{fill:none;stroke:var(--verde);stroke-width:2}} .pron{{fill:none;stroke:var(--oro);stroke-width:2.5;stroke-dasharray:6 4}} .banda{{fill:var(--oro);opacity:.18}} .corte{{stroke:var(--gris);stroke-dasharray:2 3}}
img.fig{{width:100%;border:1px solid var(--linea);border-radius:4px}} iframe{{width:100%;height:460px;border:1px solid var(--linea);border-radius:4px}}
ul.desc{{columns:2;padding-left:18px}} .peso{{color:var(--gris);font-size:12px}}
footer{{max-width:1100px;margin:auto;padding:10px 20px 30px;color:var(--gris);font-size:13px}} a{{color:var(--verde2)}}
</style></head><body>
<header><div class="barra"><img src="img/logo.svg" alt="FarmaControl">
<nav><a href="#pronostico">Pronóstico</a><a href="#desabasto">Desabasto</a><a href="#mapa">Mapa</a><a href="#perfiles">Perfiles</a><a href="#confianza">Confianza</a><a href="#datos">Datos</a></nav></div></header>
<main>
<div class="hero"><h1>Observatorio de demanda farmacéutica en Colima</h1>
<p>Cuánto se va a dispensar, dónde aprieta el desabasto y dónde está la red de farmacias, con datos que pasan por una puerta de calidad antes de llegar aquí.</p></div>
<div class="aviso"><b>Qué datos son reales.</b> La inflación (INEGI), el clima (Open-Meteo) y la red de farmacias y unidades médicas (OpenStreetMap) son reales. La operación de farmacia (recetas, piezas, vales y tiempos) es <b>simulada</b> y no contiene datos personales: demuestra el método, no la demanda real de una farmacia.</div>
<div class="kpis">
<div class="kpi"><b>{met['MAPE_pct']:.2f} %</b><span>error del pronóstico (MAPE) en 6 meses que el modelo no vio</span></div>
<div class="kpi"><b>−{d2['mejora_vs_peor_pct']:.1f} %</b><span>tiempo de procesamiento con la mejor configuración del experimento</span></div>
<div class="kpi"><b>{pca:.1f} %</b><span>de la variación explicada por 2 componentes</span></div>
<div class="kpi"><b>{criterios['cobertura_pruebas_pct']['valor']} %</b><span>cobertura de pruebas automáticas</span></div>
</div>

<section id="pronostico"><div class="preg">¿Cuánto se va a dispensar?</div><h2>Pronóstico de piezas a 6 meses</h2>
{grafica_pronostico(serie)}
<div class="lectura">Con {e1['n_periodos_mensuales']} meses de historia, el modelo {esc(NOMBRES_MODELO.get(ganador, ganador))} proyecta la demanda con una banda de 95 %. Si el valor real cae fuera de la banda, conviene revisar la existencia antes de pedir.</div>
<div class="dos"><div><table><tr><th>Mes</th><th class="n">Piezas</th><th class="n">Banda 95 %</th></tr>{filas_pron}</table></div>
<div><table><tr><th>Modelo (prueba)</th><th class="n">RMSE</th><th class="n">MAPE</th></tr>{filas_modelos}</table>
<p style="font-size:13px;color:var(--gris)">Gana el de menor error en datos no vistos, no el más complejo. Residuos: Ljung-Box p = {e1['residuos_ljung_box']['pvalue_lag6']} (rezago 6) y {e1['residuos_ljung_box']['pvalue_lag12']} (rezago 12); varianza estable (ARCH p = {e1['residuos_varianza']['arch_pvalue_lag6']}).</p></div></div></section>

<section id="desabasto"><div class="preg">¿Dónde aprieta el desabasto?</div><h2>Cierres de mes con menor abasto</h2>
<table><tr><th>Municipio</th><th>Grupo terapéutico</th><th class="n">Abasto medio</th><th class="n">Vales</th></tr>{filas_cierres}</table>
<div class="lectura">Semáforo: <span class="pill critico">crítico</span> menos de 88 % · <span class="pill alerta">alerta</span> de 88 a 94 % · <span class="pill optimo">óptimo</span> más de 94 %. Ventana de los últimos 30 días.</div></section>

<section id="mapa"><div class="preg">¿Dónde está la red?</div><h2>Farmacias y unidades médicas</h2>
<iframe src="mapa.html" title="Mapa de farmacias y unidades médicas de Colima" loading="lazy"></iframe>
<table><tr><th>Municipio</th><th class="n">Farmacias</th><th class="n">Clínicas y hospitales</th><th class="n">Total</th><th class="n">A 1 km del centro</th></tr>{filas_cob}</table>
<div class="lectura">Fuente: OpenStreetMap (ODbL), sin teléfonos, correos ni nombres de personas. El mapeo es voluntario, así que las zonas rurales pueden estar subrepresentadas.</div></section>

<section id="perfiles"><div class="preg">¿Qué perfiles existen?</div><h2>Mapa de componentes principales</h2>
<div class="dos"><div><img class="fig" src="img/e3_pca_biplot.png" alt="Biplot del PCA"></div>
<div><p><b>CP1 · Volumen y valor de dispensación</b> ({e3['pca']['varianza_explicada_pct'][0]} %): crece con los vales, el costo y las recetas.</p>
<p><b>CP2 · Presión de desabasto y demora</b> ({e3['pca']['varianza_explicada_pct'][1]} %): separa los perfiles con más abasto de los que tardan más en atender.</p>
<p>El MANOVA confirma que los grupos terapéuticos y los municipios forman perfiles distintos (traza de Pillai {e3['manova']['grupo_terapeutico']['pillai_trace']:.2f} y {e3['manova']['municipio']['pillai_trace']:.2f}, p &lt; 0.001).</p></div></div></section>

<section id="confianza"><div class="preg">¿Por qué confiar?</div><h2>Calidad y Sello TDL</h2>
<div class="dos"><div><table><tr><th>Criterio</th><th>Umbral</th><th class="n">Valor</th><th>Estado</th></tr>{filas_sello}</table>
<p style="font-size:13px;color:var(--gris)">La disponibilidad del sello usa la bitácora propia ({ok} de {len(bitacora)} corridas correctas). Medida en 23 días con el extractor heredado de BusCol, fue de 88.5 % (MTBF 96.2 h, MTTR 12.5 h). El sello es una verificación interna, no una certificación externa.</p></div>
<div><img class="fig" src="img/e2_experimento_interaccion.png" alt="Interacción del experimento">
<p style="font-size:13px;color:var(--gris)">Experimento 2³ con 24 corridas aleatorizadas: {opt['hilos']} hilos + {esc(opt['motor'])} + {esc(opt['formato']).upper()} = {opt['tiempo_medio_ms']} ms contra {d2['peor_combinacion_ms']} ms; confirmación de {d2['media_confirmacion_ms']} ms.</p></div></div></section>

<section id="datos"><div class="preg">Datos abiertos</div><h2>Descarga el dataset</h2>
<ul class="desc">{filas_desc}</ul>
<p style="font-size:13px;color:var(--gris)">Licencias: ODbL 1.0 (OpenStreetMap) y CC BY 4.0 (series, clima y simulación). Verifica la integridad con <code>sha256sum -c SHA256SUMS.txt</code>.</p></section>
</main>
<footer>FarmaControl Observatorio · Proyecto integrador Trusted Data Lab · Joel Emiliano Salazar Figueroa y Santiago García García · <a href="{REPO}">Código y documentación en GitHub</a> · <a href="https://drive.google.com/file/d/1GeJcO0wluPYqkTFotTV4zrD6sO_E7BM3/view">Video del proyecto (2 min)</a> · Página generada el {generado} desde los datos del repositorio.</footer>
</body></html>"""
    (SALIDA / "index.html").write_text(pagina, encoding="utf-8")
    (SALIDA / ".nojekyll").write_text("", encoding="utf-8")
    return SALIDA


if __name__ == "__main__":
    print(f"Sitio en {construir()}")
