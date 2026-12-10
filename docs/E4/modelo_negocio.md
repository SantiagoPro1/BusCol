# Modelo de Negocio y Sostenibilidad — FarmaControl Observatorio

## 1. Propuesta de valor y cliente que paga
- **Problema:** Las áreas de compras y farmacia toman decisiones de licitación y reabasto con archivos Excel manuales y datos históricos sin validación ni alertas de desabasto.
- **Quién paga:**
  1. **Cadenas farmacéuticas regionales y farmacias institucionales** (suscripción mensual al tablero + pronóstico de demanda y alertas de desabasto).
  2. **Laboratorios / distribuidores farmacéuticos en Colima** (acceso vía API/reporte agregado por municipio y cobertura territorial sin PII).
  3. **Dependencias de salud / auditoría** (consultoría de calidad de datos ISO/IEC 25012 sobre sus propios catálogos y lotes).

### Primer cliente
No conseguimos un cliente externo para el observatorio por la vía del proyecto. Por su cuenta, Santiago detectó que en IPECOL necesitaban una herramienta así para el control de farmacia; lo platicamos con el C. Dante Magaña Ortiz y aceptó ser nuestro cliente. El 9 de diciembre de 2026 le entregamos FarmaControl (aplicación de escritorio con el observatorio de datos) en versión final y en USB, con el oficio de entrega-recepción FC/DS/001/2026 firmado de conformidad por las tres partes. El oficio firmado se anexa al reporte entregado a los docentes; no se publica en el repositorio porque contiene firmas.

## 2. Esquema de precios y estructura de costos reales

| Concepto | Monto mensual estimado (MXN) | Notas |
|---|---:|---|
| **Precio Suscripción Tablero Pro (por entidad/cadena)** | **$4,500 MXN / mes** | Incluye pronóstico SARIMA mensual, tablero de perfiles y alertas de puerta de calidad |
| **Auditoría inicial ISO/IEC 25012 (servicio único)** | **$12,000 MXN** | Diagnóstico de catálogo, caducidades y conciliación sin PII |
| **Costo operativo — Ingesta y CI** | **$0 MXN** | GitHub Actions (capa gratuita) + fuentes abiertas INEGI, Open-Meteo y OSM |
| **Costo operativo — Hosting del tablero Streamlit** | **$0 a $250 MXN / mes** | Streamlit Community Cloud ($0) o VPS ligero dedicado ($250 MXN/mes) |
| **Margen operativo bruto estimado** | **> 94 %** | Infraestructura incremental PyArrow/Parquet con bajo consumo de memoria (1.45 MB Python) |
