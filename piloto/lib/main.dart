import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'emisor.dart';
import 'logica.dart';
import 'rutas.dart';

/// BusCol Piloto: app para el celular que va en el camión. No tiene mapa: solo transmite la
/// ubicación de la unidad, gastando los menos datos y batería posibles.
Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final emisor = Emisor(await SharedPreferences.getInstance());
  runApp(AppPiloto(emisor: emisor));
}

const rojo = Color(0xFFC1121F);
const amarillo = Color(0xFFF5B700);
const verde = Color(0xFF067647);

class AppPiloto extends StatelessWidget {
  const AppPiloto({super.key, required this.emisor});
  final Emisor emisor;

  @override
  Widget build(BuildContext context) {
    final esquema = ColorScheme.fromSeed(seedColor: rojo, brightness: Brightness.light).copyWith(
      primary: rojo,
      surface: Colors.white,
    );
    return MaterialApp(
      title: 'BusCol Piloto',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: esquema,
        scaffoldBackgroundColor: const Color(0xFFF7F8FA),
        appBarTheme: const AppBarTheme(backgroundColor: Colors.white, surfaceTintColor: Colors.transparent, elevation: 0),
        inputDecorationTheme: InputDecorationTheme(
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
        ),
        filledButtonTheme: FilledButtonThemeData(
          style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(52), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
        ),
      ),
      home: ListenableBuilder(
        listenable: emisor,
        builder: (context, _) => emisor.config.completa ? PantallaTransmision(emisor: emisor) : PantallaConfiguracion(emisor: emisor),
      ),
    );
  }
}

/// Configuración inicial: a qué servidor mandar y cómo se llama este celular.
class PantallaConfiguracion extends StatefulWidget {
  const PantallaConfiguracion({super.key, required this.emisor, this.desdeAjustes = false});
  final Emisor emisor;
  final bool desdeAjustes;

  @override
  State<PantallaConfiguracion> createState() => _PantallaConfiguracionState();
}

class _PantallaConfiguracionState extends State<PantallaConfiguracion> {
  late final _servidor = TextEditingController(text: widget.emisor.config.servidor.isNotEmpty ? widget.emisor.config.servidor : (kIsWeb ? 'http://localhost:5055' : 'http://'));
  // Ruta y unidad: de aquí sale el identificador (buscol-<ruta>-<unidad>) que reconoce la app de pasajeros.
  late String _ruta = leerIdentificador(widget.emisor.config.dispositivo)?.$1 ?? 'comala';
  late int _unidad = leerIdentificador(widget.emisor.config.dispositivo)?.$2 ?? 1;
  late int _distancia = widget.emisor.config.distanciaMinM;
  late int _turno = widget.emisor.config.horasTurno;
  String? _resultado;
  bool _probando = false;

  @override
  void dispose() {
    _servidor.dispose();
    super.dispose();
  }

  Future<void> _probar() async {
    setState(() => _probando = true);
    final error = await widget.emisor.probarConexion(_servidor.text);
    setState(() {
      _probando = false;
      _resultado = error ?? 'Conexión correcta: el servidor está escuchando.';
    });
  }

  Future<void> _guardar() async {
    await widget.emisor.guardarConfig(widget.emisor.config.copyWith(
      servidor: _servidor.text,
      dispositivo: identificador(_ruta, _unidad),
      distanciaMinM: _distancia,
      horasTurno: _turno,
    ));
    if (widget.desdeAjustes && mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Configurar este celular')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        Text('Este celular viajará en el camión y mandará su ubicación al servidor del piloto.', style: t.textTheme.bodyLarge),
        const SizedBox(height: 20),
        TextField(
          controller: _servidor,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(labelText: 'Servidor', helperText: 'Ej. http://192.168.1.10:5055 (puerto 5055 de Traccar o servidor_piloto.py)'),
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: rutaPiloto(_ruta) == null ? 'comala' : _ruta,
          isExpanded: true,
          decoration: const InputDecoration(labelText: '¿En qué ruta va este camión?'),
          items: [
            for (final r in rutasPiloto)
              DropdownMenuItem(
                value: r.id,
                child: Row(children: [
                  Container(width: 12, height: 12, decoration: BoxDecoration(color: r.color, borderRadius: BorderRadius.circular(3))),
                  const SizedBox(width: 10),
                  Expanded(child: Text('${r.nombre}  ·  sale de ${r.sale}', overflow: TextOverflow.ellipsis)),
                ]),
              ),
          ],
          onChanged: (v) => setState(() => _ruta = v ?? _ruta),
        ),
        const SizedBox(height: 16),
        Row(children: [
          Expanded(child: Text('Número de unidad', style: t.textTheme.bodyLarge)),
          IconButton.outlined(onPressed: _unidad > 1 ? () => setState(() => _unidad--) : null, icon: const Icon(Icons.remove)),
          SizedBox(
            width: 56,
            child: Text(_unidad.toString().padLeft(2, '0'), textAlign: TextAlign.center, style: t.textTheme.headlineSmall),
          ),
          IconButton.outlined(onPressed: _unidad < 99 ? () => setState(() => _unidad++) : null, icon: const Icon(Icons.add)),
        ]),
        const SizedBox(height: 6),
        Text(
          'Identificador: ${identificador(_ruta, _unidad)}. Con él, BusCol sabe sola que este celular va en la ruta a '
          '${rutaPiloto(_ruta)?.nombre ?? _ruta}. Nunca se usa el nombre del chofer.',
          style: t.textTheme.bodySmall,
        ),
        const SizedBox(height: 20),
        Text('Ahorro de datos', style: t.textTheme.titleMedium),
        const SizedBox(height: 4),
        Text('Mandar posición cada $_distancia m recorridos (más metros = menos datos, recorrido menos detallado).', style: t.textTheme.bodySmall),
        Slider(value: _distancia.toDouble(), min: 15, max: 100, divisions: 17, label: '$_distancia m', onChanged: (v) => setState(() => _distancia = v.round())),
        Text('Detenerse solo después de $_turno h (fin de turno).', style: t.textTheme.bodySmall),
        Slider(value: _turno.toDouble(), min: 1, max: 16, divisions: 15, label: '$_turno h', onChanged: (v) => setState(() => _turno = v.round())),
        const SizedBox(height: 12),
        OutlinedButton.icon(
          onPressed: _probando ? null : _probar,
          icon: _probando ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.wifi_tethering),
          label: const Text('Probar conexión'),
        ),
        if (_resultado != null) Padding(padding: const EdgeInsets.only(top: 8), child: Text(_resultado!)),
        const SizedBox(height: 16),
        FilledButton(onPressed: _guardar, child: const Text('Guardar')),
      ]),
    );
  }
}

/// Pantalla principal: un botón grande y los datos que importan en el camión.
class PantallaTransmision extends StatelessWidget {
  const PantallaTransmision({super.key, required this.emisor});
  final Emisor emisor;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final e = emisor;
    final activo = e.estado == EstadoEmisor.transmitiendo;
    final ahora = DateTime.now();
    String hace(DateTime? d) {
      if (d == null) return '—';
      final s = ahora.difference(d).inSeconds;
      return s < 60 ? 'hace $s s' : 'hace ${s ~/ 60} min';
    }

    final horasActivo = e.inicioTurno == null ? 0.0 : ahora.difference(e.inicioTurno!).inSeconds / 3600;
    final porHora = horasActivo < .05 ? null : e.bytesHoy / horasActivo;

    final aviso = switch (e.estado) {
      EstadoEmisor.sinPermiso => 'Permite el acceso a la ubicación para transmitir.',
      EstadoEmisor.gpsApagado => 'Enciende el GPS (ubicación) del celular.',
      _ => e.ultimoError,
    };

    return Scaffold(
      appBar: AppBar(
        title: Row(children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(color: rojo, borderRadius: BorderRadius.circular(7)),
            child: const Icon(Icons.directions_bus_filled_rounded, color: amarillo, size: 18),
          ),
          const SizedBox(width: 10),
          const Text('BusCol Piloto'),
        ]),
        actions: [
          IconButton(
            tooltip: 'Configuración',
            onPressed: activo
                ? null
                : () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => PantallaConfiguracion(emisor: e, desdeAjustes: true))),
            icon: const Icon(Icons.settings_outlined),
          ),
        ],
      ),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(20), children: [
          _EncabezadoRuta(dispositivo: e.config.dispositivo),
          const SizedBox(height: 20),
          Center(child: _BotonPrincipal(emisor: e)),
          const SizedBox(height: 12),
          Text(
            activo ? 'Mantén presionado para terminar el turno' : 'Toca para empezar a transmitir',
            textAlign: TextAlign.center,
            style: t.textTheme.bodyMedium?.copyWith(color: Colors.black54),
          ),
          if (aviso != null) ...[
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: amarillo.withValues(alpha: .15), borderRadius: BorderRadius.circular(8), border: Border.all(color: amarillo)),
              child: Text(aviso, style: t.textTheme.bodyMedium),
            ),
          ],
          const SizedBox(height: 24),
          _Fila('Última posición enviada', hace(e.ultimoEnvioOk)),
          _Fila('Precisión del GPS', e.ultimaLectura == null ? '—' : '± ${e.ultimaLectura!.precisionM.round()} m'),
          _Fila('Velocidad', e.ultimaLectura == null ? '—' : '${(e.ultimaLectura!.velocidadMs * 3.6).round()} km/h'),
          _Fila('Pendientes por enviar', '${e.cola.length}', destacar: e.cola.length > 0),
          _Fila('Posiciones enviadas hoy', '${e.enviadosHoy}'),
          _Fila('Lecturas ahorradas', '${e.descartadas}', ayuda: 'No se mandaron porque el camión casi no se movió.'),
          _Fila('Datos usados hoy', formatoBytes(e.bytesHoy), ayuda: porHora == null ? null : '≈ ${formatoBytes(porHora.round())} por hora'),
          const SizedBox(height: 20),
          Text(
            'Solo se envía la ubicación de la unidad, nunca datos del chofer. '
            'Se detiene sola después de ${e.config.horasTurno} h.'
            '${kIsWeb ? ' En el navegador, deja esta pestaña abierta y la pantalla encendida.' : ''}',
            style: t.textTheme.bodySmall?.copyWith(color: Colors.black54),
            textAlign: TextAlign.center,
          ),
        ]),
      ),
    );
  }
}

class _BotonPrincipal extends StatelessWidget {
  const _BotonPrincipal({required this.emisor});
  final Emisor emisor;

  @override
  Widget build(BuildContext context) {
    final activo = emisor.estado == EstadoEmisor.transmitiendo;
    final iniciando = emisor.estado == EstadoEmisor.iniciando;
    final color = activo ? verde : rojo;
    return Semantics(
      button: true,
      label: activo ? 'Transmitiendo. Mantén presionado para terminar el turno' : 'Iniciar turno y transmitir ubicación',
      child: GestureDetector(
        onTap: activo || iniciando ? null : emisor.iniciar,
        // Terminar requiere mantener presionado: evita apagarlo por accidente con el camión en movimiento.
        onLongPress: activo ? emisor.detener : null,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          width: 210,
          height: 210,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: color,
            boxShadow: [BoxShadow(color: color.withValues(alpha: .35), blurRadius: activo ? 40 : 16, spreadRadius: activo ? 6 : 0)],
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            iniciando
                ? const CircularProgressIndicator(color: Colors.white)
                : Icon(activo ? Icons.sensors_rounded : Icons.play_arrow_rounded, size: 64, color: Colors.white),
            const SizedBox(height: 8),
            Text(
              iniciando ? 'INICIANDO…' : (activo ? 'TRANSMITIENDO' : 'INICIAR TURNO'),
              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18, letterSpacing: .5),
            ),
          ]),
        ),
      ),
    );
  }
}

class _Fila extends StatelessWidget {
  const _Fila(this.etiqueta, this.valor, {this.ayuda, this.destacar = false});
  final String etiqueta;
  final String valor;
  final String? ayuda;
  final bool destacar;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFE5E8EC)))),
      child: Row(children: [
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(etiqueta, style: t.textTheme.bodyLarge),
            if (ayuda != null) Text(ayuda!, style: t.textTheme.bodySmall?.copyWith(color: Colors.black54)),
          ]),
        ),
        Text(
          valor,
          style: t.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
            color: destacar ? rojo : null,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ]),
    );
  }
}

/// Encabezado grande: en qué ruta y unidad va este celular (para que el chofer lo confirme de un vistazo).
class _EncabezadoRuta extends StatelessWidget {
  const _EncabezadoRuta({required this.dispositivo});
  final String dispositivo;

  @override
  Widget build(BuildContext context) {
    final t = Theme.of(context);
    final leido = leerIdentificador(dispositivo);
    final ruta = leido == null ? null : rutaPiloto(leido.$1);
    final color = ruta?.color ?? Colors.grey;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border(left: BorderSide(color: color, width: 6), top: const BorderSide(color: Color(0xFFE5E8EC)),
            right: const BorderSide(color: Color(0xFFE5E8EC)), bottom: const BorderSide(color: Color(0xFFE5E8EC))),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('RUTA', style: t.textTheme.labelSmall?.copyWith(color: Colors.black54, letterSpacing: .8)),
        Text(ruta?.nombre ?? 'Ruta sin identificar', style: t.textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(
          [
            if (leido != null) 'Unidad ${leido.$2.toString().padLeft(2, '0')}',
            if (ruta != null) 'sale de ${ruta.sale}',
          ].join(' · '),
          style: t.textTheme.titleMedium,
        ),
        const SizedBox(height: 4),
        Text(dispositivo, style: t.textTheme.bodySmall?.copyWith(color: Colors.black45)),
      ]),
    );
  }
}
