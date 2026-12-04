import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/hora.dart';
import '../../core/tema.dart';
import '../../core/widgets.dart';
import '../../data/modelos.dart';
import '../../estado.dart';
import 'reporte.dart';

class BuzonPage extends ConsumerStatefulWidget {
  const BuzonPage({super.key, this.rutaId, this.unidad, this.paradaId});

  final String? rutaId;
  final String? unidad;
  final String? paradaId;

  @override
  ConsumerState<BuzonPage> createState() => _BuzonPageState();
}

class _BuzonPageState extends ConsumerState<BuzonPage> {
  final _formulario = GlobalKey<FormState>();
  final _unidad = TextEditingController();
  final _parada = TextEditingController();
  final _descripcion = TextEditingController();
  final _focoParada = FocusNode();
  final _borrando = <String>{};
  CategoriaReporte? _categoria;
  String? _rutaId;
  Parada? _paradaElegida;
  bool _enviando = false;
  int _version = 0;

  @override
  void initState() {
    super.initState();
    final datos = ref.read(datosProvider);
    _rutaId = datos.rutas.any((r) => r.id == widget.rutaId)
        ? widget.rutaId
        : null;
    _unidad.text = widget.unidad ?? '';
    final parada = widget.paradaId == null
        ? null
        : datos.parada(widget.paradaId!);
    if (parada != null && parada.rutas.isNotEmpty) {
      _paradaElegida = parada;
      _parada.text = datos.nombreParada(parada);
    }
  }

  @override
  void dispose() {
    _unidad.dispose();
    _parada.dispose();
    _descripcion.dispose();
    _focoParada.dispose();
    super.dispose();
  }

  Future<void> _enviar() async {
    if (_enviando || !_formulario.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _enviando = true);
    final reporte = Reporte(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      fechaHora: ref.read(relojProvider),
      categoria: _categoria!,
      rutaId: _rutaId,
      unidad: _unidad.text.trim().isEmpty ? null : _unidad.text.trim(),
      paradaId: _paradaElegida?.id,
      descripcion: _descripcion.text.trim(),
    );
    try {
      await ref.read(reportesProvider.notifier).agregar(reporte);
      if (!mounted) return;
      _formulario.currentState!.reset();
      setState(() {
        _categoria = null;
        _rutaId = null;
        _paradaElegida = null;
        _unidad.clear();
        _parada.clear();
        _descripcion.clear();
        _version++;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Reporte de prueba guardado. No se envió a la concesionaria',
          ),
        ),
      );
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'No pudimos guardar tu reporte. Intenta de nuevo; conservamos lo que escribiste.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _enviando = false);
    }
  }

  Future<void> _borrar(Reporte reporte) async {
    if (_borrando.contains(reporte.id)) return;
    setState(() => _borrando.add(reporte.id));
    try {
      await ref.read(reportesProvider.notifier).borrar(reporte.id);
    } on Object {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No pudimos borrar el reporte. Intenta de nuevo.'),
        ),
      );
    } finally {
      if (mounted) setState(() => _borrando.remove(reporte.id));
    }
  }

  @override
  Widget build(BuildContext context) {
    final datos = ref.watch(datosProvider);
    final reportes = ref.watch(reportesProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reportes'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: Tokens.e16),
            child: AvisoSimulado(compacto: true),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final formulario = _crearFormulario(datos);
            final historial = _historial(datos, reportes);
            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.all(Tokens.e16),
              child: constraints.maxWidth >= Tokens.anchoAmplio
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: formulario),
                        const SizedBox(width: Tokens.e24),
                        Expanded(child: historial),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        formulario,
                        const SizedBox(height: Tokens.e24),
                        historial,
                      ],
                    ),
            );
          },
        ),
      ),
    );
  }

  Widget _crearFormulario(DatosBusCol datos) => Card(
    child: Padding(
      padding: const EdgeInsets.all(Tokens.e16),
      child: Form(
        key: _formulario,
        autovalidateMode: AutovalidateMode.onUserInteraction,
        child: AbsorbPointer(
          absorbing: _enviando,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                'Nuevo reporte',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: Tokens.e8),
              const Text(
                'Este buzón es de prueba. Tus reportes se guardan solo en este dispositivo.',
              ),
              const SizedBox(height: Tokens.e12),
              const Text(
                'Privacidad: no pedimos datos personales. Evita incluir nombres, teléfonos o domicilios en la descripción.',
              ),
              const SizedBox(height: Tokens.e24),
              FormField<CategoriaReporte>(
                key: ValueKey('categoria-$_version'),
                validator: (value) =>
                    value == null ? 'Elige qué quieres reportar.' : null,
                builder: (campo) => Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Categoría'),
                    const SizedBox(height: Tokens.e8),
                    Wrap(
                      spacing: Tokens.e8,
                      runSpacing: Tokens.e8,
                      children: [
                        for (final categoria in CategoriaReporte.values)
                          ConstrainedBox(
                            constraints: const BoxConstraints(
                              minHeight: 48,
                              minWidth: 48,
                            ),
                            child: ChoiceChip(
                              avatar: Icon(categoria.icono, size: 18),
                              label: Text(categoria.etiqueta),
                              padding: const EdgeInsets.symmetric(
                                horizontal: Tokens.e8,
                                vertical: Tokens.e8,
                              ),
                              selected: _categoria == categoria,
                              onSelected: _enviando
                                  ? null
                                  : (_) {
                                      setState(() => _categoria = categoria);
                                      campo.didChange(categoria);
                                    },
                            ),
                          ),
                      ],
                    ),
                    if (campo.hasError)
                      Padding(
                        padding: const EdgeInsets.only(top: Tokens.e8),
                        child: Text(
                          campo.errorText!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: Tokens.e16),
              DropdownButtonFormField<String>(
                key: ValueKey('ruta-$_version'),
                initialValue: _rutaId ?? '',
                isExpanded: true,
                itemHeight: null,
                decoration: const InputDecoration(labelText: 'Ruta (opcional)'),
                items: [
                  const DropdownMenuItem(
                    value: '',
                    child: Text('Sin especificar'),
                  ),
                  for (final ruta in datos.rutas)
                    DropdownMenuItem(
                      value: ruta.id,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: Tokens.e8,
                        ),
                        child: Row(
                          children: [
                            InsigniaRuta(ruta),
                            const SizedBox(width: Tokens.e8),
                            Expanded(child: Text(ruta.nombre)),
                          ],
                        ),
                      ),
                    ),
                ],
                // El elemento elegido se pinta compacto: dentro del campo no cabe la fila del menú.
                selectedItemBuilder: (context) => [
                  const Align(alignment: Alignment.centerLeft, child: Text('Sin especificar')),
                  for (final ruta in datos.rutas)
                    Row(children: [
                      InsigniaRuta(ruta, tamano: 24),
                      const SizedBox(width: Tokens.e8),
                      Expanded(child: Text(ruta.nombre, overflow: TextOverflow.ellipsis)),
                    ]),
                ],
                onChanged: _enviando
                    ? null
                    : (id) => setState(() => _rutaId = id == '' ? null : id),
              ),
              const SizedBox(height: Tokens.e16),
              TextFormField(
                controller: _unidad,
                enabled: !_enviando,
                textCapitalization: TextCapitalization.characters,
                decoration: const InputDecoration(
                  labelText: 'Unidad (opcional)',
                  hintText: 'Ej. SIM-COM-03',
                ),
              ),
              const SizedBox(height: Tokens.e16),
              Autocomplete<Parada>(
                textEditingController: _parada,
                focusNode: _focoParada,
                displayStringForOption: datos.nombreParada,
                optionsBuilder: (value) {
                  final consulta = value.text.trim().toLowerCase();
                  if (consulta.isEmpty) return const Iterable<Parada>.empty();
                  return datos.paradasConServicio.where(
                    (p) =>
                        datos.nombreParada(p).toLowerCase().contains(consulta),
                  );
                },
                onSelected: (parada) => setState(() => _paradaElegida = parada),
                fieldViewBuilder:
                    (context, controller, focusNode, onSubmitted) =>
                        TextFormField(
                          controller: controller,
                          focusNode: focusNode,
                          enabled: !_enviando,
                          decoration: const InputDecoration(
                            labelText: 'Parada (opcional)',
                            hintText: 'Busca por nombre',
                          ),
                          onFieldSubmitted: (_) => onSubmitted(),
                          onChanged: (texto) {
                            if (_paradaElegida != null &&
                                texto != datos.nombreParada(_paradaElegida!)) {
                              _paradaElegida = null;
                            }
                          },
                          validator: (texto) =>
                              (texto ?? '').trim().isNotEmpty &&
                                  (_paradaElegida == null ||
                                      texto !=
                                          datos.nombreParada(_paradaElegida!))
                              ? 'Selecciona una parada de la lista o deja el campo vacío.'
                              : null,
                        ),
              ),
              const SizedBox(height: Tokens.e16),
              TextFormField(
                controller: _descripcion,
                enabled: !_enviando,
                minLines: 3,
                maxLines: 6,
                maxLength: 500,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: _categoria == CategoriaReporte.otro
                      ? 'Descripción (obligatoria)'
                      : 'Descripción (opcional)',
                  alignLabelWithHint: true,
                  hintText:
                      'Agrega detalles que ayuden a entender lo que pasó.',
                ),
                validator: (texto) =>
                    _categoria == CategoriaReporte.otro &&
                        (texto ?? '').trim().isEmpty
                    ? 'Describe lo que pasó para esta categoría.'
                    : null,
              ),
              const SizedBox(height: Tokens.e16),
              FilledButton.icon(
                onPressed: _enviando ? null : _enviar,
                icon: _enviando
                    ? const SizedBox.square(
                        dimension: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.send_outlined),
                label: Text(_enviando ? 'Guardando…' : 'Enviar reporte'),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _historial(DatosBusCol datos, List<Reporte> reportes) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text('Mis reportes', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: Tokens.e12),
      if (reportes.isEmpty)
        const EstadoVacio(
          icono: Icons.markunread_mailbox_outlined,
          titulo: 'Todavía no tienes reportes',
          detalle: 'Los reportes de prueba que guardes aparecerán aquí.',
        ),
      for (final reporte in reportes)
        Padding(
          padding: const EdgeInsets.only(bottom: Tokens.e12),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(Tokens.e16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(reporte.categoria.icono),
                      const SizedBox(width: Tokens.e8),
                      Expanded(
                        child: Text(
                          reporte.categoria.etiqueta,
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      IconButton(
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        tooltip:
                            'Borrar reporte de ${reporte.categoria.etiqueta.toLowerCase()}',
                        onPressed: _borrando.contains(reporte.id)
                            ? null
                            : () => _borrar(reporte),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                  Text(
                    '${fechaCorta(reporte.fechaHora)} ${reporte.fechaHora.year} · ${hhmm(reporte.fechaHora)} · Colima',
                  ),
                  const SizedBox(height: Tokens.e8),
                  if (reporte.rutaId == null)
                    const Text('Ruta sin especificar'),
                  for (final ruta in datos.rutas.where(
                    (r) => r.id == reporte.rutaId,
                  ))
                    Row(
                      children: [
                        InsigniaRuta(ruta),
                        const SizedBox(width: Tokens.e8),
                        Expanded(child: Text(ruta.nombre)),
                      ],
                    ),
                  if (reporte.unidad != null) Text('Unidad: ${reporte.unidad}'),
                  if (reporte.paradaId != null &&
                      datos.parada(reporte.paradaId!) != null)
                    Text(
                      'Parada: ${datos.nombreParada(datos.parada(reporte.paradaId!)!)}',
                    ),
                  if (reporte.descripcion.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: Tokens.e8),
                      child: Text(reporte.descripcion),
                    ),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}
