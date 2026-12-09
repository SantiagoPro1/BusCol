# Declaración de Ética, Legalidad y Gobernanza de Datos (E2)

**Proyecto:** FarmaControl Observatorio  
**Marco legal:** Ley Federal de Protección de Datos Personales en Posesión de los Particulares (LFPDPPP), LGPDPPSO y Ley Federal del Derecho de Autor (México).

## 1. Fuentes utilizadas, términos de uso y `robots.txt`

| Fuente | Acceso y frecuencia | Términos y licencia | Cumplimiento de `robots.txt` y cortesía |
|---|---|---|---|
| **INEGI — INPC Mensual** (`conjunto_de_datos_inpc_indicador_mensual_csv.zip`) | Descarga abierta sin token; máximo 1 vez al día | Datos Abiertos INEGI (uso libre con cita de fuente) | `ExtractorEtico` verifica `robots.txt`, usa `User-Agent` honesto y respeta pausa ≥ 1.5 s |
| **Open-Meteo Archive API** | API REST JSON sin llave (`archive-api.open-meteo.com`) | CC BY 4.0 con atribución a Open-Meteo | Petición única de histórico consolidado con pausa ≥ 1.5 s |
| **OpenStreetMap vía Overpass API** | Endpoint analítico `/api/interpreter`, 1 vez cada 24 h | **ODbL 1.0** (`© OpenStreetMap contributors`) | No se hace scraping al sitio web; se usa `/api/interpreter` bajo su Política de Uso Aceptable (<10,000 req/día) con reintentos exponenciales |
| **Simulador Operativo ERP (`simulado=1`)** | Generación local determinista en Python | **CC BY 4.0** | No accede a SQL Server privado de IPECOL ni expone inventarios o recetas reales |

## 2. Política estricta de Cero Datos Personales (Cero PII)
1. **Exclusión total de PII del ERP:** No se extraen, almacenan ni procesan nombres de derechohabientes, CURP, carnets, números telefónicos, cédulas médicas ni folios individuales de recetas.
2. **Lista blanca en OpenStreetMap (`CAMPOS_PERMITIDOS`):** Aunque Overpass es una fuente pública, el extractor `extractores/farmacias_osm.py` filtra explícitamente los atributos y **descarta etiquetas `phone`, `email`, `contact:*` o nombres personales** antes de persistir datos en Bronce.
3. **Verificación automatizada:** La puerta de calidad Pandera (`pipeline/e1_limpieza.py`) y la suite `tests/` bloquean cualquier tabla que contenga columnas PII prohibidas.

## 3. Mitigación de sesgos conocidos
- **Sesgo de mapeo voluntario (VGI) en OSM:** Los municipios urbanos (Colima y Villa de Álvarez) tienen mejor cobertura cartográfica que zonas rurales; se documenta como limitación en `docs/E3/datasheet.md` y no se interpreta como censo oficial único.
- **Sesgo macro del INPC abierto:** El paquete abierto sin token provee subíndices agregados (*INPC General*, *Mercancías*, *Servicios*) y no el precio unitario de cada medicamento genérico; se documenta explícitamente y se admite `INEGI_TOKEN` opcional para ampliar desglose.
- **Datos operativos simulados:** Toda métrica de abasto, vales y tiempos lleva `simulado=1` y se declara como demostración metodológica calibrada al dominio de FarmaControl.
