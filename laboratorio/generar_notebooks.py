"""Genera y ejecuta los tres notebooks del laboratorio estadístico (E1, E2 y E3).

Cada notebook hace el análisis paso a paso sobre los datos del repositorio (capa Oro,
Plata y corridas guardadas del experimento) y queda ejecutado, con tablas y gráficas
visibles en GitHub. No vuelve a medir tiempos: el experimento se analiza desde sus CSV.

Uso: python laboratorio/generar_notebooks.py   (requiere nbformat, nbclient e ipykernel)
"""
from __future__ import annotations

from pathlib import Path

import nbformat as nbf
from nbclient import NotebookClient

LAB = Path(__file__).resolve().parent

COMUN = r"""from pathlib import Path
import importlib.util, json, warnings
import numpy as np
import pandas as pd
import matplotlib.pyplot as plt
from scipy import stats
warnings.filterwarnings("ignore")
pd.set_option("display.precision", 4)
RAIZ = Path.cwd().parent if Path.cwd().name == "laboratorio" else Path.cwd()
RES = RAIZ / "laboratorio" / "resultados"
VERDE, ORO = "#0E4D45", "#B8954A"

def cargar(nombre):
    spec = importlib.util.spec_from_file_location(nombre.replace(".py", ""), RAIZ / "laboratorio" / nombre)
    mod = importlib.util.module_from_spec(spec); spec.loader.exec_module(mod)
    return mod"""

AVISO = ("> **FarmaControl Observatorio** · Trusted Data Lab · Joel Emiliano Salazar Figueroa y Santiago García García.  \n"
         "> La inflación (INEGI) y el clima (Open-Meteo) son reales; la operación de farmacia es simulada (`simulado=1`) "
         "y no contiene datos personales.")


def md(texto: str):
    return nbf.v4.new_markdown_cell(texto)


def code(texto: str):
    return nbf.v4.new_code_cell(texto)


def notebook_e1():
    return [
        md("# E1 · Pronóstico de la demanda mensual de medicamentos\n\n"
           "**Pregunta:** ¿cuántas piezas se dispensarán por mes en los próximos 6 meses y qué modelo lo predice con menos error?\n\n" + AVISO),
        code(COMUN),
        md("## 1. La serie\nPiezas dispensadas por mes (suma de los 5 grupos terapéuticos y los 4 municipios)."),
        code("sel = cargar('01b_seleccion_aic_e1.py')\ny = sel.serie_mensual(RAIZ)\nprint(f'{len(y)} meses: {y.index[0]:%Y-%m} a {y.index[-1]:%Y-%m}')\n"
             "display(y.describe().to_frame('piezas').T)\n"
             "fig, ax = plt.subplots(figsize=(10, 3.4)); ax.plot(y, color=VERDE); ax.set_title('Piezas dispensadas por mes'); ax.grid(alpha=.3); plt.show()"),
        md("## 2. Descomposición\nSe compara la descomposición aditiva con la multiplicativa y se elige la que deja un residuo con menor variación relativa (coeficiente de variación)."),
        code("from statsmodels.tsa.seasonal import seasonal_decompose\n"
             "add = seasonal_decompose(y, model='additive', period=12)\nmul = seasonal_decompose(y, model='multiplicative', period=12)\n"
             "cv_add = add.resid.dropna().std() / y.mean(); cv_mul = (mul.resid.dropna() - 1).std()\n"
             "print(f'CV residuo aditivo = {cv_add:.5f} · multiplicativo = {cv_mul:.5f} -> se elige', 'multiplicativa' if cv_mul < cv_add else 'aditiva')\n"
             "fig = mul.plot(); fig.set_size_inches(10, 6); plt.show()"),
        md("## 3. Estacionariedad (Dickey-Fuller aumentada)\nH₀: la serie tiene raíz unitaria (no es estacionaria)."),
        code("from statsmodels.tsa.stattools import adfuller, acf, pacf, ccf\n"
             "tabla = pd.DataFrame([adfuller(y)[:2], adfuller(y.diff().dropna())[:2]], index=['Nivel', 'Primera diferencia'], columns=['ADF', 'p'])\n"
             "display(tabla)\nprint('Conclusión: en nivel no es estacionaria; con d = 1 sí lo es.')"),
        md("## 4. Autocorrelación\nACF y PACF de la serie diferenciada, y correlación con una segunda variable (INPC de mercancías y lluvia)."),
        code("from statsmodels.graphics.tsaplots import plot_acf, plot_pacf\n"
             "fig, ax = plt.subplots(1, 2, figsize=(11, 3.4)); plot_acf(y.diff().dropna(), lags=15, ax=ax[0]); plot_pacf(y.diff().dropna(), lags=15, ax=ax[1], method='ywm'); plt.show()\n"
             "e1 = json.loads((RES / 'e1_series_tiempo.json').read_text(encoding='utf-8'))\nprint('Correlaciones cruzadas:', e1['correlaciones']['cruzada_inpc_mercancias'], '(INPC mercancías),', e1['correlaciones']['cruzada_precipitacion_mm'], '(lluvia)')"),
        md("## 5. Elección del orden SARIMA con una regla fijada de antemano\n"
           "Se ajustan SARIMA(p,1,q)(1,0,0,12) con p, q ∈ {0,1,2} **solo con el entrenamiento**. Se descartan los órdenes cuyos residuos no pasan la puerta 3 "
           "(Ljung-Box en los rezagos 6 y 12, ARCH y F de varianza, α = 0.05) y entre los demás gana el de menor AIC. Los residuos del periodo de arranque "
           "(inicialización difusa) se excluyen porque distorsionan las pruebas."),
        code("grid = json.loads((RES / 'e1_aic_grid.json').read_text(encoding='utf-8'))\n"
             "tabla = pd.DataFrame(grid['rejilla'])[['orden', 'AIC', 'ljung_box_p_lag6', 'ljung_box_p_lag12', 'arch_p', 'f_varianza_p', 'pasa_puerta_3', 'RMSE_prueba']]\n"
             "display(tabla)\nprint('Orden elegido:', grid['orden_elegido'])"),
        md("## 6. Cuatro modelos evaluados en 6 meses que no vieron\nGana el de menor error en prueba, no el más sofisticado."),
        code("comp = pd.DataFrame(e1['comparativa_modelos_prueba_6m']).T\ndisplay(comp)\nprint('Ganador:', e1['modelo_ganador'])"),
        md("## 7. Residuos del modelo ganador (serie completa)"),
        code("from statsmodels.tsa.statespace.sarimax import SARIMAX\n"
             "fit = SARIMAX(y, order=(grid['p_elegido'], 1, grid['q_elegido']), seasonal_order=(1, 0, 0, 12), enforce_stationarity=False, enforce_invertibility=False).fit(disp=False)\n"
             "res = pd.Series(fit.resid).iloc[fit.loglikelihood_burn:]\n"
             "display(pd.Series(sel.diagnostico_residuos(res)).to_frame('valor'))\n"
             "fig, ax = plt.subplots(1, 2, figsize=(11, 3.2)); ax[0].plot(res, color=VERDE); ax[0].axhline(0, color='grey'); ax[0].set_title('Residuos'); stats.probplot(res, plot=ax[1]); plt.show()"),
        md("**Lectura:** la varianza de los residuos es estable (ARCH y F) y son normales (Shapiro). Ljung-Box pasa en el rezago 6; en el rezago 12 queda en el "
           "límite de α = 0.05 al reajustar con toda la serie, así que la banda de 95 % puede ser algo estrecha en horizontes largos."),
        md("## 8. Pronóstico con banda de 95 %"),
        code("pron = pd.read_csv(RES / 'e1_pronostico_serie.csv')\nfut = pron[pron.tipo != 'Historico']\ndisplay(fut)\n"
             "hist = pron[pron.tipo == 'Historico']\nfig, ax = plt.subplots(figsize=(10, 3.4)); ax.plot(hist.periodo, hist.piezas_dispensadas, color=VERDE, label='Histórico')\n"
             "ax.plot(fut.periodo, fut.piezas_dispensadas, color=ORO, ls='--', label='Pronóstico'); ax.fill_between(fut.periodo, fut.ic_95_inf, fut.ic_95_sup, color=ORO, alpha=.2, label='Banda 95 %')\n"
             "ax.set_xticks(pron.periodo[::6]); ax.tick_params(axis='x', rotation=45); ax.legend(); ax.grid(alpha=.3); plt.show()"),
        md("## Para el cliente\nEl modelo anticipa cuántas piezas se dispensarán cada mes con un error medio cercano al 1 %. Si el consumo real cae fuera de la banda, "
           "conviene revisar existencias antes de pedir. El resultado corresponde a la operación simulada; con datos reales hay que repetir la validación."),
    ]


def notebook_e2():
    return [
        md("# E2 · Experimento factorial sobre el pipeline de datos\n\n"
           "**Pregunta:** ¿qué combinación de hilos, motor de lectura y formato de escritura procesa más rápido los archivos diarios, sin errores?\n\n" + AVISO),
        code(COMUN + "\nimport statsmodels.api as sm\nfrom statsmodels.formula.api import ols"),
        md("## 1. Diseño 2³ con 3 réplicas y orden aleatorio\nFactores: hilos (1/4), motor (pandas `csv_std` / PyArrow) y formato (CSV/Parquet). 24 corridas sobre una copia local de los últimos 60 días de Bronce. "
           "No se bloqueó: todas las corridas fueron en la misma máquina y sesión, y la aleatorización reparte la carga del sistema."),
        code("d = pd.read_csv(RES / 'e2_experimento_2k3.csv')\ndisplay(d.sort_values('orden_aleatorio').head(8))\nprint('Errores en las corridas:', int(d.errores.sum()))"),
        md("## 2. ANOVA de efectos fijos"),
        code("m = ols('tiempo_ms ~ C(hilos) * C(motor) * C(formato)', data=d).fit()\ndisplay(sm.stats.anova_lm(m, typ=2))"),
        md("## 3. Supuestos del ANOVA\nNormalidad de los residuos (Shapiro-Wilk) e igualdad de varianzas entre las 8 celdas (Levene)."),
        code("sw = stats.shapiro(m.resid); lev = stats.levene(*[g.tiempo_ms.values for _, g in d.groupby(['hilos', 'motor', 'formato'])])\n"
             "print(f'Shapiro-Wilk p = {sw.pvalue:.4f} · Levene p = {lev.pvalue:.4f}')\nstats.probplot(m.resid, plot=plt.figure(figsize=(4.5, 3.4)).gca()); plt.show()"),
        md("## 4. Efectos e interacción"),
        code("medias = d.groupby(['hilos', 'motor', 'formato']).tiempo_ms.mean().round(1).unstack('formato')\ndisplay(medias)\n"
             "fig, ax = plt.subplots(1, 2, figsize=(11, 3.4))\nfor motor, g in d.groupby('motor'):\n    gm = g.groupby('formato').tiempo_ms.mean(); ax[0].plot(gm.index, gm.values, marker='o', label=motor)\n"
             "ax[0].set_title('Motor × formato'); ax[0].legend(); ax[0].set_ylabel('ms')\nfor h, g in d.groupby('hilos'):\n    gm = g.groupby('motor').tiempo_ms.mean(); ax[1].plot(gm.index, gm.values, marker='o', label=f'{h} hilos')\n"
             "ax[1].set_title('Hilos × motor'); ax[1].legend(); plt.show()"),
        md("## 5. Combinación óptima y corrida de confirmación"),
        code("e2 = json.loads((RES / 'e2_experimento.json').read_text(encoding='utf-8'))['diseno_2k3']\nprint('Óptimo:', e2['combinacion_optima'])\n"
             "print(f\"Peor combinación: {e2['peor_combinacion_ms']} ms -> mejora {e2['mejora_vs_peor_pct']} %\")\nprint('Confirmación (ms):', e2['corridas_confirmacion_ms'], '· media', e2['media_confirmacion_ms'])"),
        md("## 6. Diseño de dos factores con tres niveles (3 × 3)\nVentana de días (15/30/60) × compresión Parquet (none/snappy/zstd), 3 réplicas aleatorizadas (27 corridas, datos crudos guardados)."),
        code("t = pd.read_csv(RES / 'e2_experimento_3x3.csv')\nm3 = ols('tiempo_ms ~ C(dias_ventana) * C(compresion)', data=t).fit()\ndisplay(sm.stats.anova_lm(m3, typ=2))\n"
             "print(f'Shapiro-Wilk p = {stats.shapiro(m3.resid).pvalue:.4f} · Levene p = {stats.levene(*[g.tiempo_ms.values for _, g in t.groupby([\"dias_ventana\", \"compresion\"])], center=\"median\").pvalue:.4f}')\n"
             "display(t.groupby(['dias_ventana', 'compresion']).tiempo_ms.mean().round(1).unstack())"),
        md("La normalidad no se cumple (ni en escala logarítmica), así que, según la puerta 3, la conclusión se toma de un método que no depende de ese supuesto: **ANOVA sobre rangos** y **Kruskal-Wallis**."),
        code("t['rango'] = t.tiempo_ms.rank()\ndisplay(sm.stats.anova_lm(ols('rango ~ C(dias_ventana) * C(compresion)', data=t).fit(), typ=2))\n"
             "print('Kruskal-Wallis ventana p =', round(stats.kruskal(*[g.tiempo_ms for _, g in t.groupby('dias_ventana')]).pvalue, 6))\n"
             "print('Kruskal-Wallis compresión p =', round(stats.kruskal(*[g.tiempo_ms for _, g in t.groupby('compresion')]).pvalue, 6))"),
        md("**Lectura:** la ventana de días determina el tiempo; la compresión no cambia el tiempo de forma significativa, así que se elige por espacio en disco."),
        md("## 7. Diseño completo 2⁴ contra fraccionado 2⁴⁻¹\nSe agrega un cuarto factor D (compresión). El fraccionado usa el generador **D = ABC**, así que la relación de definición es **I = ABCD** (resolución IV)."),
        code("import itertools\ncompleto = pd.DataFrame(list(itertools.product([-1, 1], repeat=4)), columns=['A_hilos', 'B_motor', 'C_formato', 'D_compresion'])\n"
             "fracc = completo[completo.D_compresion == completo.A_hilos * completo.B_motor * completo.C_formato].reset_index(drop=True)\n"
             "print(f'Completo: {len(completo)} corridas · fraccionado: {len(fracc)} corridas · ahorro {1 - len(fracc) / len(completo):.0%}')\ndisplay(fracc)\n"
             "print('Alias: A = BCD, B = ACD, C = ABD, D = ABC; AB = CD, AC = BD, AD = BC')"),
    ]


def notebook_e3():
    return [
        md("# E3 · Perfiles multivariados de grupos terapéuticos y municipios\n\n"
           "**Pregunta:** ¿los grupos terapéuticos y los municipios forman perfiles distintos cuando se miran juntas recetas, abasto, tiempo de atención, vales, costo e inflación?\n\n" + AVISO),
        code(COMUN + "\nimport pingouin as pg\nfrom sklearn.decomposition import PCA\nfrom sklearn.preprocessing import StandardScaler\nfrom statsmodels.multivariate.manova import MANOVA"),
        md("## 1. Matriz multivariada"),
        code("mv = cargar('03_multivariado_e3.py')\nget_ipython().run_line_magic('matplotlib', 'inline')  # el script fija el modo Agg\ndf = pd.read_parquet(RAIZ / 'data' / 'plata' / 'erp_mensual_integrado.parquet')\nX = df[mv.VARS_NUMERICAS].astype(float)\n"
             "print(X.shape[0], 'observaciones ×', X.shape[1], 'variables')\ndisplay(X.describe().T[['mean', 'std', 'min', 'max']])\ndisplay(X.corr().round(2))"),
        md("## 2. Normalidad multivariada\nHenze-Zirkler y gráfica Q-Q de distancias de Mahalanobis contra cuantiles χ²."),
        code("hz = pg.multivariate_normality(X, alpha=0.05)\nprint(f'Henze-Zirkler HZ = {hz.hz:.4f}, p = {hz.pval:.4g}, normal = {hz.normal}')\n"
             "d2 = np.sort(np.einsum('ij,jk,ik->i', X.values - X.mean().values, np.linalg.pinv(X.cov().values), X.values - X.mean().values))\n"
             "q = stats.chi2.ppf((np.arange(1, len(d2) + 1) - .5) / len(d2), df=X.shape[1])\nplt.figure(figsize=(5, 4)); plt.scatter(q, d2, s=8, color=VERDE, alpha=.6); plt.plot([0, q.max()], [0, q.max()], color=ORO, ls='--')\n"
             "plt.xlabel('Cuantiles χ²'); plt.ylabel('Mahalanobis²'); plt.show()"),
        md("**Lectura:** no hay normalidad multivariada. Por eso el PCA se hace con variables estandarizadas y en el MANOVA se interpreta la traza de Pillai."),
        md("## 3. Componentes principales (variables estandarizadas)"),
        code("Z = StandardScaler().fit_transform(X)\npca = PCA().fit(Z)\nvar = pd.DataFrame({'varianza_%': pca.explained_variance_ratio_ * 100, 'acumulada_%': pca.explained_variance_ratio_.cumsum() * 100}, index=[f'CP{i+1}' for i in range(X.shape[1])])\n"
             "display(var.round(2))\ncargas = pd.DataFrame(pca.components_[:2].T, index=mv.VARS_NUMERICAS, columns=['CP1 · Volumen y valor', 'CP2 · Presión de desabasto y demora'])\ndisplay(cargas.round(3))"),
        code("proj = pca.transform(Z)[:, :2]\nfig, ax = plt.subplots(1, 2, figsize=(12, 4.2))\nax[0].bar(var.index, var['varianza_%'], color=VERDE); ax[0].plot(var.index, var['acumulada_%'], color=ORO, marker='o'); ax[0].set_title('Sedimentación')\n"
             "for g, idx in df.groupby('grupo_terapeutico').groups.items():\n    ax[1].scatter(proj[df.index.get_indexer(idx), 0], proj[df.index.get_indexer(idx), 1], s=8, alpha=.6, label=g)\n"
             "for v, (a, b) in zip(mv.VARS_NUMERICAS, pca.components_[:2].T):\n    ax[1].arrow(0, 0, a * 3, b * 3, color='black', head_width=.08); ax[1].text(a * 3.3, b * 3.3, v, fontsize=7)\n"
             "ax[1].set_xlabel('CP1'); ax[1].set_ylabel('CP2'); ax[1].legend(fontsize=7); ax[1].set_title('Biplot'); plt.show()"),
        md("## 4. MANOVA\nCuatro respuestas a la vez (recetas, abasto, tiempo y vales) explicadas por grupo terapéutico y municipio."),
        code("respuestas = ['recetas_atendidas', 'tasa_abasto_pct', 'tiempo_atencion_medio_seg', 'vales_emitidos']\n"
             "print(MANOVA.from_formula(' + '.join(respuestas) + ' ~ C(grupo_terapeutico) + C(municipio)', data=df).mv_test())"),
        md("## 5. Supuestos del MANOVA: homogeneidad de covarianzas (M de Box)"),
        code("for factor in ('grupo_terapeutico', 'municipio'):\n    print(factor, mv._box_m(df, respuestas, factor), '· tamaños:', df[factor].value_counts().unique())"),
        md("**Lectura:** la M de Box rechaza la homogeneidad (es muy sensible con n = 940). Como el diseño está balanceado (188 observaciones por grupo y 235 por municipio), "
           "la traza de Pillai sigue siendo válida, y con ella las diferencias entre grupos son significativas. Hacer cuatro ANOVA por separado inflaría el error tipo I y no vería "
           "que abasto y vales se mueven en sentido contrario."),
    ]


def main() -> None:
    destinos = {
        "01_series_tiempo_e1.ipynb": notebook_e1(),
        "02_experimento_factorial_e2.ipynb": notebook_e2(),
        "03_multivariado_e3.ipynb": notebook_e3(),
    }
    for nombre, celdas in destinos.items():
        nb = nbf.v4.new_notebook()
        nb.cells = celdas
        nb.metadata["kernelspec"] = {"name": "python3", "display_name": "Python 3", "language": "python"}
        NotebookClient(nb, timeout=600, kernel_name="python3", resources={"metadata": {"path": str(LAB)}}).execute()
        nbf.write(nb, LAB / nombre)
        print(f"{nombre}: {len(nb.cells)} celdas ejecutadas")


if __name__ == "__main__":
    main()
