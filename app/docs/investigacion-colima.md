# Investigación: transporte público de Colima

> Investigación de Codex CLI (`gpt-6-astra`, con búsqueda web) del 2026-11-26, revisada por Claude y corregida con el conocimiento local del equipo: en Los Rojos operan **Los Rojos (cooperativa), Nuevo Horizonte y Flecha Amarilla ("Tonilitas")**; Rápidos de Colima es aparte; en la Central Foránea operan ETN, Primera Plus, Autovías/La Línea y Sur de Jalisco. Es la base de `assets/data/red.json`.

**BusCol debe separar empresa, terminal y ruta. “Los Rojos” nombra tanto una cooperativa como una terminal compartida; no equivale a Rápidos de Colima.** Investigación con corte al **26 de noviembre de 2026**. No modifiqué archivos.

**A. Verificación de los cinco supuestos**

| Supuesto | Veredicto | Evidencia y corrección |
|---|---|---|
| 1. Existe Los Rojos en Blvd. Rodolfo Chávez Carrillo | **Correcto.** | El INE registra la **Terminal Suburbana de Autobuses El Manchón**, boulevard Rodolfo Chávez Carrillo s/n, Villas del Bosque, CP 28050, entre Paseo del Arroyo y Bosque de Cedros. [INE, 2025](https://ine.mx/wp-content/uploads/2025/05/PJ25_COL_Listado-Ubicacion-IntegracionCasillas.pdf). |
| 2. Salen exactamente ocho rutas, divididas como propone la app | **Incorrecto como catálogo y clasificación.** | Hay más destinos: Tepames, Piscila, Pueblo Juárez y Zapotitlán de Vadillo, entre otros. Villa de Álvarez tiene transporte urbano integrado con Colima. No confirmé las salidas propuestas a Cuauhtémoc e Ixtlahuacán. [Meganoticias, marzo de 2025](https://www.meganoticias.mx/colima/noticia/sin-motivo-los-rojos-bloquean-accesos-de-central-el-manchon/604956). |
| 3. Frecuencias y horarios indicados | **No verificables como vigentes.** | No encontré respaldo actualizado para **ninguno** de los ocho intervalos —15/20/20/30/60/30/90/60 minutos— ni sus ventanas horarias. En marzo de 2025 se anunció alternancia por hora entre dos empresas del corredor costero; no acredita el horario actual. [Acuerdo reportado](https://www.meganoticias.mx/colima/noticia/rojos-y-nuevo-horizonte-unifican-tarifas-para-aliviar-conflicto/605326). |
| 4. Nuevo Horizonte opera allí; Flecha Amarilla va hacia Tonila | **Correcto para Nuevo Horizonte; respaldo histórico para Tonila.** | Nuevo Horizonte aparece operando en El Manchón en 2025. Colima–Tonila aparece como Flecha Amarilla/“Tonilitas” en 2020; terminal y condiciones actuales pendientes. [Reapertura, 2025](https://www.meganoticias.mx/COLIMA/noticia/tras-acuerdos-reabren-la-central-de-los-rojos-en-colima/605140), [ColimaPM, 2020](https://www.colimapm.com/Inicio/Noticia/142725). |
| 5. UTC−6 sin horario de verano | **Correcto actualmente.** | Colima pertenece a la Zona Centro y no participa en el cambio estacional fronterizo. [CENAM](https://www.cenam.mx/hora_oficial/). |

**B. Hallazgos por tema**

**Terminales**

Para las fichas siguientes: **T1 = Los Rojos/El Manchón**, con la dirección del INE indicada arriba; **T2 = Central de Autobuses de Colima, foránea**, Libramiento Guadalajara–Manzanillo s/n, **km 3, colonia Nuevo Paraíso**, según [ETN](https://etn.com.mx/destinos-y-terminales/terminal-central-colima.html).

Son instalaciones distintas. No confirmé una terminal adicional llamada **“Central Norte”** ni **“El Mechón”**. “Terminal Nuevo Horizonte” aparece en un [distribuidor de boletos](https://www.reservamos.mx/central-autobuses/t-colima-terminal-nuevo-horizonte) sobre Rodolfo Chávez Carrillo; no hay evidencia suficiente para crear un tercer inmueble independiente de T1.

**Fichas de empresas y organizaciones**

**NC = no confirmado para 2026.** Los colores describen unidades fotografiadas, no una norma uniforme de toda la flota. Cuando sólo consta una marca, no la presento como razón social.

| Empresa / identidad | Terminal y destinos documentados | Horario, tarifa y colores |
|---|---|---|
| **Los Rojos**: Sociedad Cooperativa de Autotransporte Colima, Armería, Cuyutlán, Manzanillo S.C.L. | **T1**. Tecomán, Armería y Manzanillo. Identidad documentada por [AFmedios, 2025](https://www.afmedios.com/gerente-de-operaciones-de-la-central-de-los-rojos-expresa-solidaridad-con-las-victimas-y-asegura-que-empresa-se-hara-responsable/). | Diciembre de 2025: Tecomán **$100**, Armería **$120**, Manzanillo directo **$170**; vigencia 2026 NC. Unidades predominantemente **rojas**. [Tarifas](https://www.meganoticias.mx/colima/noticia/sorpresota-para-usuarios-autobuses-los-rojos-aumentan-sus-tarifas/687397), [fotografía](https://www.portalcolima.com/tecoman/rehabilitaran-paradero-de-autobuses-de-los-rojos-en-la-av-insurgentes/). |
| **Autobuses Nuevo Horizonte, S.A. de C.V.** | **T1**; Tecomán y Manzanillo vía Tecomán. Armería aparece en el acuerdo compartido de 2025. La prensa identifica su operación con Sur de Jalisco. Razón social en [registro estatal](https://proveedores.col.gob.mx/proveedores/r/index.php/portal/proveedores_giro/485111). | Diciembre de 2025: Tecomán **$34**, Manzanillo **$110**; cifras históricas, no tarifa asegurada hoy. Horarios NC. Fotografía de unidad **blanca y roja**. [Reporte](https://www.meganoticias.mx/colima/noticia/sorpresota-para-usuarios-autobuses-los-rojos-aumentan-sus-tarifas/687397), [imagen](https://rotativalibre.com/index.php/noticias/verNoticia/2299). |
| **Rápidos de Colima / Rapi2s**, marca | Su web anuncia Colima–Manzanillo y Colima–Tecomán; Reservamos también comercializa Guadalajara–Colima. **Terminal exacta en Colima NC**. No acredité que sea la cooperativa Los Rojos. | Publicidad oficial con unidades **verdes**. Horarios y tarifa aplicable a una fecha: consultar venta; promociones sin vigencia clara no deben fijarse. [Web](https://rapi2s.com.mx/), [Reservamos](https://reservamos.mx/grupo-autobuses/rapidos-de-colima). |
| **Flecha Amarilla / “Tonilitas”** | Colima–Tonila documentado históricamente, con referencias a Quesería y Alcaraces. **Terminal actual NC**; no confirmé prolongación del mismo servicio a Ciudad Guzmán o Guadalajara. | Fotografías históricas muestran unidades **blancas**, no necesariamente amarillas. Tarifa, frecuencia y razón social exacta del servicio actual NC. No reutilizar el horario de contingencia de 2020. [ColimaPM](https://www.colimapm.com/Inicio/Noticia/142725), [Meganoticias](https://www.meganoticias.mx/colima/noticia/servicio-de-tonilitas-opera-con-normalidad-anaya-rojas/75649). |
| **Sur de Jalisco**, marca | **T2**, hacia Ciudad Guzmán y Guadalajara según directorio 2026; presencia en **T1 mediante Nuevo Horizonte**, según prensa. | Directorio: Guzmán 05:30–21:30, **$220**; Guadalajara 05:30–19:30, **$475**. **Referencias secundarias, pendientes de validación**; colores NC. [Directorio](https://www.140mexico.com/colima/central-de-autobuses-de-colima/). |
| **Autovías / La Línea**, marcas | **T2**. Guadalajara, Manzanillo, CDMX Poniente y Morelia en su oferta oficial. | Corridas y tarifas por fecha; colores locales NC. Su página difiere en dirección —km 2, Oriental—: conservar la discrepancia, no crear otra terminal automáticamente. [Autovías](https://www.autovias.com.mx/boletos-autobus/colima.html). |
| **Primera Plus**, marca de Grupo Flecha Amarilla | **T2**. Guadalajara acreditado por boleto de 2025; Manzanillo en directorio 2026. No confundir la marca con el servicio Tonilitas. | Boleto histórico Colima–Guadalajara: **$540**, 06:30; no representa frecuencia ni precio actual. Colores NC para flota local. [Boleto oficial archivado](https://admiweb.col.gob.mx/archivos_prensa/banco_img/file_697bc8829e8e1_06fv_DIMC_27_29NOV25.pdf). |
| **ETN / Turistar**, marcas | **T2**; Guadalajara y Manzanillo documentados. | Horarios/precios variables. Terminal confirmada por empresa; colores locales NC. [ETN](https://etn.com.mx/destinos-y-terminales/terminal-central-colima.html), [rutas](https://etn.com.mx/doters/rutas-boleto-recompensa.pdf). |
| **Transportes Colimenses** | La empresa localizada en Carlos de la Madrid Béjar **315-D**, Leandro Valle, Villa de Álvarez, es de **carga y paquetería**. | No incorporar su catálogo como rutas de pasajeros. Existe además **Autotransportes Colimenses, S.A. de C.V.**, registrado históricamente con “TONILA PI”; su operación actual requiere investigación adicional. [Empresa](https://www.transportescolimenses.mx/), [padrón estatal](https://www.col.gob.mx/transparencia/archivos/portal/2020101913144689_CONCESIONES-3er-trimestre-secretaria-movilidad.pdf). |

Otros operadores que deben tener registros separados: **SINTRA**, **Sistema Urbano de Transportes Colima–Villa de Álvarez** y **SOCACOVA**, documentados conjuntamente en [2025](https://adcolima.mx/2025/05/21/ieea-y-subsemov-trabajan-para-combatir-rezago-educativo-en-el-sector-transportista-del-estado-de-colima/). No confirmé la asignación actual de cada número de ruta, bases ni colores.

El acuerdo suburbano identifica también a las cooperativas **Colima–Comala–Hacienda San Antonio S.C.L.**, **Colima–Pueblo Juárez S.C.L.** y concesionarios individuales: Comala y Coquimatlán **no deben atribuirse automáticamente a Los Rojos**. [Periódico Oficial](https://periodicooficial.col.gob.mx/p/25042026/sup02/226042501.pdf).

**Tarifas, territorio y uso local**

- **Urbano Colima–Villa de Álvarez: $12 general/$6 preferencial**, última tarifa general oficial localizada; los $12 siguen corroborados en octubre de 2026. [Movilidad](https://www.col.gob.mx/Portal/detalle_noticia/NjMxMDY%3D).
- **Colima–Comala y Colima–Coquimatlán: $16 desde el 20 de abril de 2026**, acuerdo publicado el 25. Descuento del **50 %** para estudiantes, personas mayores y personas con discapacidad: **$8** en esos trayectos, acreditando condición. No extender automáticamente ese descuento a todos los servicios federales. [Acuerdo](https://periodicooficial.col.gob.mx/p/25042026/sup02/226042501.pdf), [declaración de Movilidad](https://www.meganoticias.mx/COLIMA/noticia/incrementan-400-tarifas-del-transporte-suburbano-de-comala-y-coquimatlan/726527).
- **Villa de Álvarez se alcanza en urbano**. La ruta 29 aparece como norte de Villa–centro de Colima; TransCol publica fichas 4 y 29, pero no pude certificar sus trazados completos actuales. [Directorio local](https://localizanet.com/?rutas=907865), [TransCol](https://www.transcol.com.mx/rutas/colima/ruta-4).
- **Zona metropolitana:** la delimitación federal *Metrópolis de México 2020*, publicada en 2023, comprende **Colima, Comala y Villa de Álvarez**. El PIMUS anterior empleaba cinco, agregando **Coquimatlán y Cuauhtémoc**. Guardar versión y fuente. [Delimitación, pp. 160–161](https://bitacoraterritorial.guerrero.gob.mx/wp-content/uploads/2024/09/Metropolis_Mexico_2020_part1.pdf), [PIMUS](https://www.col.gob.mx/transparencia/archivos/portal/2017051212581248_Plan_Integral_Movilidad_Urbana_Sustentable_ZM_Colima_Villa_de_Alvarez.pdf).
- **Pago y apps:** existe tarjeta **TC/TransCol** y app con rutas, ubicación y saldo; no acredita cobertura total ni aceptación en cada suburbano. Rápidos tiene app de boletos. [TransCol](https://transcol.com.mx/), [Rápidos](https://play.google.com/store/apps/details?hl=es&id=com.gho.rcolima).
- Referencias útiles: **Jardín Núñez, Jardín San Francisco, jardín principal de Villa, El Torito, Hospital Regional y Complejo Administrativo**. Las rutas nocturnas de Feria son especiales, no horarios habituales. [Operativo oficial 2026](https://www.col.gob.mx/Portal/detalle_noticia/NjcxNTY%3D).
- El rediseño seguía en preparación: el **24/11/2026** se anunciaron ajustes para **enero–febrero de 2027**. [AFmedios](https://www.afmedios.com/movilidad-preve-ajustar-rutas-de-transporte-publico-en-colima-a-mas-tardar-en-febrero-de-2027-villa-de-alvarez-concentra-mayores-carencias/).

**C. Cambios concretos y tabla para JSON**

**Seguro:** sustituir “Metro” por **“Camiones urbanos”** y el segundo grupo por **“Suburbanos y foráneos”**, con subtipo visible. Usar “ruta”, “parada”, “salida”, “pasaje” y “Los Rojos”. Eliminar frecuencias inventadas y mostrar **“Horario por confirmar”**.

Modelo propuesto: `empresa_id`, `marca`, `terminal_id`, `destino`, `tipo`, `tarifa`, `fecha_fuente`, `estado_verificacion`. Una fila por servicio; `null` significa desconocido.

| `destino` desde Colima | `empresa_id` | `terminal_id` | `estado_verificacion` |
|---|---|---|---|
| Villa de Álvarez | `null` — asignar operador por ruta urbana | `null` — paradas urbanas | Red confirmada; trazado pendiente |
| Comala | `null` — varios concesionarios | `T1` | Destino confirmado |
| Coquimatlán | `null` — varios concesionarios | `T1` | Destino confirmado |
| Minatitlán | `null` | `T1` | Destino documentado; empresa pendiente |
| Tecomán | `rojos` | `T1` | Documentado 2025 |
| Tecomán | `nuevo_horizonte` | `T1` | Documentado 2025 |
| Armería | `rojos` | `T1` | Documentado 2025 |
| Armería | `nuevo_horizonte` | `T1` | Acuerdo 2025; reconfirmar |
| Manzanillo | `rojos` | `T1` | Documentado diciembre 2025 |
| Manzanillo | `nuevo_horizonte` | `T1` | Vía Tecomán |
| Manzanillo | `autovias_linea` / `primera_plus` / `etn` | `T2` | Crear una fila por marca |
| Tecomán | `sur_jalisco_nuevo_horizonte` | `T2` | Fuente secundaria; separar operador al validar |
| Guadalajara / Ciudad Guzmán | `sur_jalisco` | `T2` | Fuente secundaria |
| Tecomán / Manzanillo | `rapidos_colima` | `null` | Ruta anunciada; terminal pendiente |
| Tonila | `null` — “Tonilitas” | `null` | Evidencia histórica |
| Cuauhtémoc / Ixtlahuacán | `null` | `null` | **Salida actual no confirmada** |

**Dudoso:** mantener fuera de navegación activa las filas pendientes; no identificar empresas sólo por color, ni fusionar terminales por nombres comerciales. Para todas las rutas, dejar `headway_minutes`, primera y última salida en `null` hasta obtener horarios fechados.

**D. Fuentes y límites**

Se priorizaron INE, Periódico Oficial, Gobierno de Colima, delimitación INEGI–SEDATU–CONAPO y operadores; la prensa local permitió distinguir empresas y cambios de 2025–2026. Los enlaces están junto a cada hallazgo.

Los accesos de mapas y tarifas de **semov.col.gob.mx** redirigieron al portal general. No pude confirmar un padrón operativo completo de 2026, todas las libreas ni las salidas actuales a Cuauhtémoc e Ixtlahuacán. Las fichas marcadas **NC** no deben convertirse en datos afirmativos de producción.