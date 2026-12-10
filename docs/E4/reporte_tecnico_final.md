# Reporte Técnico Final — FarmaControl Observatorio (E4)

**Autores:** Joel Emiliano Salazar Figueroa · Santiago García García  
**Fecha:** Diciembre 2026 · **Licencia código/datos simulados:** CC BY 4.0 · **Datos OSM:** ODbL 1.0

## 1. Arquitectura y fuentes
```text
INEGI INPC (real, 2003-2026) ──┐
Open-Meteo Colima (real, 47m) ─┼─▶ BRONCE (data/bronce/ + bitacora.csv)
OSM Overpass (156 pts, ODbL) ──┤
ERP Simulador (simulado=1) ────┘
       │  pipeline/e1_limpieza.py (Pandera) + pipeline/e3_optimizado.py (Arrow + SHA-256)
       ├──▶ CUARENTENA (data/cuarentena/)
       ▼
     PLATA (Parquet particionado diario + mensual integrado + GeoPandas EPSG:4326)
       │  Cruce espacial 1 km (EPSG:6369) + agregaciones
       ▼
      ORO (data/oro/) ──▶ dataset/ (Frictionless + SHA256SUMS.txt) + tablero/app.py
```

## 2. Limpieza estadística y puertas de calidad
1. **Puerta 1 (Validación de datos):** `pipeline/e1_limpieza.py` (Pandera) y `pipeline/e3_optimizado.py` (9 reglas por lote en Arrow). Ningún registro malo se borra en silencio; pasa a `data/cuarentena/`.
2. **Puerta 2 (Integración continua):** `.github/workflows/ci.yml` ejecuta `ruff`, `pip-audit`, `pytest` y `calidad/sello_tdl.py`.
3. **Puerta 3 (Supuestos estadísticos):** cada análisis verifica sus supuestos (ADF en E1, Shapiro-Wilk/Levene en E2, Henze-Zirkler + Pillai en E3) antes de publicar hallazgos.

## 3. Resumen estadístico (verificado en `laboratorio/`)
- **E1 Series de tiempo (`01_series_tiempo_e1.py`):** 47 meses (`2023-01` a `2026-11`). Orden SARIMA elegido con regla previa (residuos de entrenamiento que pasan Ljung-Box, ARCH y F de varianza; menor AIC): **SARIMA(2,1,2)(1,0,0,12)** (`MAE=515.41`, `RMSE=596.71`, `MAPE=1.06%`, `AIC=449.57`). Ganó a Holt-Winters (`RMSE=687.77`). Residuos del reajuste completo sin los 15 de arranque: Ljung-Box `p=0.2653` (lag 6) y `p=0.0476` (lag 12, en el límite), ARCH `p=0.14`, F de varianza `p=0.44` y Shapiro `p=0.81`.
- **E2 Experimento factorial (`02_experimento_factorial_e2.py`):** Diseño 2³ (24 corridas): óptimo **4 hilos + PyArrow** (`59.08 ms`, mejora de `60.49 %`, confirmado en `65.95 ms`; Shapiro-Wilk `p=0.2133`, Levene `p=0.7897`). Diseño 3×3 (18 corridas) y matriz 2⁴ vs 2⁴⁻¹ Resolución IV (50 % ahorro).
- **E3 Multivariado (`03_multivariado_e3.py`):** 940 obs × 6 variables. Henze-Zirkler `8.1918` (`p=0.0`) → uso robusto de Pillai y PCA sobre matriz estandarizada. CP1+CP2 = `73.62 %` varianza; MANOVA significativo por grupo terapéutico (`Wilks=0.00118`, `Pillai=2.4629`) y municipio (`Wilks=0.0196`, `Pillai=1.8105`).

## 4. Sistema de calidad, auditoría y Sello TDL
- **Normas aplicadas:** Plan SQA IEEE 730, ISO/IEC 25010, ISO/IEC 25012, MoProSoft (Nivel 2), CMMI (PP, PMC, VER, VAL, CM) y PSP.
- **Auditoría cerrada:** 5 hallazgos atendidos (`0 críticos abiertos`, `calidad/auditoria_cruzada.md`).
- **Reproducción por un tercero:**
  ```powershell
  pip install -r requirements.txt
  python pipeline/e3_optimizado.py --completo
  python -m pytest tests -v
  streamlit run tablero/app.py
  ```

## 5. Reproducción y operación
Usar Python 3.12 y crear un entorno virtual. Instalar requirements.txt. Para reproducir sin red con la captura incluida, ejecutar en este orden:

    python pipeline/e1_limpieza.py
    python pipeline/e2_geoespacial.py
    python pipeline/e3_optimizado.py --completo
    python pipeline/publicar_dataset.py
    python -m pytest tests --cov=extractores --cov=pipeline --cov-report=json:calidad/coverage.json
    python calidad/sello_tdl.py --strict
    streamlit run tablero/app.py

Para actualizar las fuentes, ejecutar primero los cuatro extractores indicados en README.md. Consultar data/bronce/bitacora.csv para errores y data/cuarentena para rechazos. Conservar las capturas y sus hashes antes de actualizar. La reconstrucción --completo permite regenerar Plata/Oro si el manifiesto queda desactualizado. Los modelos se regeneran con los tres scripts de laboratorio; sus tiempos dependen del equipo.

## 6. Verificación final y límites
La continuación del 9 de diciembre cerró el filtrado incompleto de nombres, la comparación desigual del benchmark y la publicación sin sello estricto. Resultado: 21 pruebas, cobertura 67.44 %, Ruff y prueba funcional del tablero aprobados. El detalle y las tareas externas pendientes están en ESTADO-ENTREGA.md.

El sello es interno y no certifica cumplimiento ISO ni auditoría externa. La evaluación de normas es académica. Demanda y vales son simulados; ni los pronósticos ni los perfiles prueban necesidades reales. La disponibilidad refleja las corridas registradas, no semanas de servicio continuo. No hay despliegue público ni evidencia de entrega escolar en este cierre local.
