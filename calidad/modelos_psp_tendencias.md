# Modelos de Proceso, Retrospectiva PSP y Tendencias (Entrega E3)

## 1. Autoevaluación contra MoProSoft (NMX-I-059-NYCE) y CMMI

- **MoProSoft (Categoría Operación — Administración de Proyectos Específicos y Desarrollo/Mantenimiento):** el equipo alcanza **Nivel 2 (Gestionado)** en planeación documentada (`docs/E0/propuesta.md`), seguimiento de tiempo/defectos (`calidad/`), control de configuración en Git con etiquetas (`e0`–`e4`) y verificación automatizada (`pytest`). Brecha principal para Nivel 3: institucionalizar revisiones formales entre múltiples proyectos de la organización.
- **CMMI (Áreas de práctica aplicables):**
  - *Project Planning (PP)* y *Project Monitoring & Control (PMC)*: **Nivel 2** cubierto con cronograma, hitos y registros PSP.
  - *Verification (VER)* y *Validation (VAL)*: **Nivel 2–3** cubierto con puerta de calidad Pandera, pruebas de equivalencia E2=E3 y corrida de confirmación factorial.
  - *Configuration Management (CM)*: **Nivel 2** cubierto con repositorio Git, ramas/tags y manifiesto SHA-256.

## 2. Tabla comparativa de modelos y normas de calidad

| Modelo / Norma | Enfoque principal | Unidad / Alcance | Aplicación en este observatorio |
|---|---|---|---|
| **ISO 9001** | Gestión de calidad por procesos y satisfacción del cliente | Organización / procesos | Trazabilidad documental y cierre de auditoría cruzada |
| **MoProSoft (NMX-I-059)** | Industria de software en México (PyMEs/equipos pequeños) | Alta dirección, Gerencia, Operación | Estructura ligera de entregas E0–E4 y control de cambios |
| **SPICE (ISO/IEC 15504 / 33000)** | Evaluación de capacidad de procesos (niveles 0 a 5) | Atributos por proceso individual | Evaluación de madurez del proceso de ingestión y validación |
| **CMMI** | Madurez organizacional por áreas de práctica | Niveles 1 a 5 (Inicial a Optimizado) | Control de configuración, verificación y medición cuantitativa |
| **PSP / TSP** | Disciplina individual (PSP) y de equipo autogestionado (TSP) | Ingeniero individual / equipo | Registros `tiempo-*.csv`, `defectos-*.csv` y revisión por pares |

## 3. Retrospectiva PSP (con datos de `calidad/*.csv`)
- Se registraron **7 defectos reales** entre ambos integrantes durante E0–E3 (4 de Santiago, 3 de Joel).
- **Eliminación temprana:** 5 de 7 defectos (**71.4 %**) fueron detectados y corregidos en fase de **revisión** antes de llegar a pruebas finales, cumpliendo la meta de ≤ 30 % de defectos escapados a fase de pruebas (**28.6 %** en pruebas).
- **Tiempo total invertido:** registrado en bloques auditables por fase (`planeacion`, `diseno`, `codigo`, `revision`, `pruebas`, `documentacion`) con tiempos de corrección entre 10 y 20 minutos por defecto.

## 4. Tendencia actual aplicada: DataOps y Observabilidad de Datos
En lugar de validar datos manualmente al final, el observatorio adopta principios de **DataOps** y **Observabilidad de Datos**:
1. **Freshness & Volume:** `data/bronce/bitacora.csv` mide duración, estado y volumen de cada ingesta automática.
2. **Schema & Quality Contracts:** puertas en Pandera/Arrow envían anomalías a `data/cuarentena/` con motivo explícito.
3. **Lineage & Reproducibility:** firmas SHA-256 deterministas y CI en GitHub Actions que bloquean cambios que rompen pruebas o contratos.
