# Investigación de diseño — BusCol app

> **Nota (v0.2, 2026-11-26):** el usuario pidió un estilo más formal y listo para ventas. Los tokens de abajo (verde, Manrope/Source Sans) se sustituyeron por la dirección "corporativo claro" (azul marino, Inter, bordes de 1 px) en `lib/core/tema.dart`. Los patrones UX y el microcopy siguen vigentes.

> Generada por Codex CLI (modelo `gpt-6-astra`, con búsqueda web) el 2026-11-26 y revisada por Claude. Es la base de `lib/core/tema.dart` y del microcopy de la app.

**1. Diez patrones UX aplicables**

Propuesta propia para BusCol, basada en fuentes oficiales consultadas; las decisiones siguientes adaptan patrones generales al prototipo.

1. **Simulación siempre visible.** Qué: distintivo persistente en las cinco pantallas, junto a llegadas y métricas. Por qué: evita interpretar la demostración como servicio real. Flutter: componente compartido con texto e icono, sin animación ni posibilidad de ocultarlo. Distinguir procedencia y antigüedad es un patrón documentado en [transporte](https://transitapp.com/faqs-en).

2. **Mapa con ficha de selección.** Qué: tocar un camión abre ruta, sentido, siguiente parada y llegada. Por qué: conecta ubicación con una decisión. Flutter: `Stack` y `DraggableScrollableSheet`; en web amplia, panel lateral. Mantener selección al desplazar el mapa; recentrar únicamente mediante botón.

3. **Cuenta regresiva coherente.** Qué: “Llega en 6 min”, hora estimada y “3 min de retraso respecto al horario”. Por qué: espera y retraso significan cosas distintas. Flutter: derivar todo del mismo reloj de simulación; actualizar por minuto y anunciar únicamente cambios relevantes mediante `Semantics`.

4. **Vigencia explícita.** Qué: mostrar última actualización; ante datos vencidos, detener movimiento y sustituir la cuenta por “Estimación no disponible”. Por qué: evita precisión ficticia. Flutter: estados separados de carga, vigente y desactualizado. Las [prácticas GTFS](https://old.gtfs.org/realtime/best-practices/) distinguen actualización del mensaje y antigüedad de la posición.

5. **Recorrido con sentido inequívoco.** Qué: “Los Rojos → Comala”, con paradas anteriores, actual y siguientes; distinguir llegada de salida en terminal. Por qué: previene tomar el sentido contrario. Flutter: `ListView` con línea vertical, etiquetas y botón para cambiar sentido; conservar legibilidad de paradas recorridas.

6. **Alternativa accesible al mapa.** Qué: lista de camiones y paradas con idéntica información. Por qué: facilita lectores de pantalla y navegación por teclado. Flutter: `Semantics`, orden de foco y controles etiquetados; probar TalkBack, VoiceOver y texto ampliado según la [guía Flutter](https://docs.flutter.dev/ui/accessibility).

7. **Lectura bajo el sol.** Qué: paneles opacos, texto fuerte y controles de 48×48 píxeles lógicos. Por qué: mejora lectura y precisión táctil. Flutter: restricciones mínimas y escalado tipográfico. WCAG AA exige [4.5:1 en texto normal](https://www.w3.org/WAI/WCAG20/Understanding/contrast-minimum.html), [3:1 en componentes esenciales](https://www.w3.org/WAI/WCAG22/Understanding/non-text-contrast.html); su mínimo web es [24×24 CSS px, con excepciones](https://www.w3.org/WAI/WCAG22/Understanding/target-size-minimum.html). Validar físicamente al sol.

8. **Reporte breve y contextual.** Qué: precargar ruta, unidad y parada; pedir categoría y descripción, con foto opcional. Por qué: reduce esfuerzo. Flutter: `Form`, validación junto al campo, conservación del borrador y prevención de envíos duplicados; confirmar solamente el resultado efectivamente realizado.

9. **Tablero que explica sus cifras.** Qué: puntualidad, retraso mediano y percentil 90, muestra y cobertura; separar adelantados. Por qué: un promedio oculta extremos. Flutter: tarjetas y tabla accesible. Mostrar definición configurable de puntualidad, periodo y denominador; este enfoque aparece en [operación de transporte](https://www.goswift.ly/performance-insights).

10. **Comparaciones operativas consistentes.** Qué: barras pico/valle por metropolitana/foránea, filtros visibles y acceso al detalle por ruta. Por qué: permite localizar problemas. Flutter: `SegmentedButton`, `FilterChip`, `LayoutBuilder` y tabla alternativa; mismas escalas y franjas horarias explícitas, siguiendo principios de [dashboards](https://learn.microsoft.com/en-us/power-bi/create-reports/service-dashboards-design-tips).

**2. Tokens propios**

Identidad: superficies minerales del volcán, verde profundo de palmeras y azul costero contenido; sin ilustraciones turísticas decorativas.

| Token | Claro | Oscuro |
|---|---|---|
| Primario | `#176B61` | `#8CD5C8` |
| Secundario | `#365D7C` | `#A4CBEA` |
| Superficie | `#FAF8F2` | `#141B18` |
| Texto principal | `#202923` | `#E5E9E2` |
| Error | `#BA1A1A` | `#FFB4AB` |
| Éxito | `#28643D` | `#98D6A7` |
| Advertencia | `#805600` | `#F2C66D` |

Texto sobre acentos: blanco en claro; `#141B18` en oscuro. Texto principal/superficie supera 14:1 en ambos modos. Centralizar roles en `ColorScheme`, tipografía en `TextTheme` y éxito/advertencia en `ThemeExtension`, conforme al enfoque de [Material 3 en Flutter](https://docs.flutter.dev/release/breaking-changes/material-3-default).

Claves propuestas, pendientes de nomenclatura operativa:

| Ruta desde Los Rojos | Color |
|---|---|
| M1 · Villa de Álvarez | `#2457A7` |
| M2 · Comala | `#087C8C` |
| M3 · Coquimatlán | `#3D7139` |
| M4 · Cuauhtémoc | `#827000` |
| F1 · Tecomán | `#B44B24` |
| F2 · Manzanillo | `#A43571` |
| F3 · Minatitlán | `#7046A3` |
| F4 · Ixtlahuacán | `#505B66` |

Sobre mapa claro desaturado: líneas de 4 px con halo blanco de 2 px por lado; los ocho colores superan 4.9:1 contra blanco. Añadir clave y destino; verificar daltonismo y cruces, pues el color solo no garantiza distinción.

- **Tipografía:** títulos [Manrope](https://fonts.google.com/specimen/Manrope) 600, 24/28; texto [Source Sans 3](https://fonts.google.com/specimen/Source+Sans+3) 400/600, 16/24; llegada 40/44.
- **Radios:** controles 12, tarjetas 16, paneles 24.
- **Espaciado:** 4, 8, 12, 16, 24, 32.
- **Movimiento:** respuesta 120 ms, transición 220 ms, panel 300 ms; camiones interpolados sobre el recorrido. Respetar movimiento reducido.

**3. Microcopy**

- Badge: **“GPS simulado · Demostración”**. Detalle: “Ubicaciones y llegadas de ejemplo”.
- Sin resultados: “No encontramos rutas con esos filtros. Prueba quitando alguno”.
- Sin unidades: “No hay camiones activos en esta simulación”.
- Inminente: “Tu camión está por llegar · menos de 1 min”.
- Retraso: “Lleva 5 min de retraso. Llegada estimada: 14:35”.
- Incidente: “Incidente reportado en esta ruta. Información pendiente de confirmar”.
- Confirmación: “Reporte de prueba guardado. No se envió a la concesionaria”, únicamente si se guardó.

**4. Cinco errores frecuentes**

- **Todo compite:** destacar llegada y siguiente acción; reducir decoración.
- **Botones sin respuesta:** completar estados de éxito, error y recuperación.
- **Datos contradictorios:** compartir reloj y modelo entre mapa, parada y tablero.
- **Colores como único lenguaje:** acompañarlos con claves, texto e iconos.
- **Diseño para una captura:** validar pantallas pequeñas, teclado, texto ampliado y movimiento reducido.