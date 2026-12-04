import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../estado.dart';

enum CategoriaReporte {
  retraso('Retraso', Icons.schedule),
  accidente('Accidente', Icons.warning_amber_rounded),
  unidadLlena('Unidad llena', Icons.groups_outlined),
  conductor('Conductor', Icons.person_outline),
  paradaDanada('Parada dañada', Icons.bus_alert_outlined),
  otro('Otro', Icons.more_horiz);

  const CategoriaReporte(this.etiqueta, this.icono);
  final String etiqueta;
  final IconData icono;
}

@immutable
class Reporte {
  const Reporte({
    required this.id,
    required this.fechaHora,
    required this.categoria,
    this.rutaId,
    this.unidad,
    this.paradaId,
    required this.descripcion,
  });

  final String id;

  /// Hora de pared de Colima, con la misma convención que relojProvider.
  final DateTime fechaHora;
  final CategoriaReporte categoria;
  final String? rutaId;
  final String? unidad;
  final String? paradaId;
  final String descripcion;

  Map<String, dynamic> toJson() => {
    'id': id,
    'fechaHora': fechaHora.toIso8601String(),
    'categoria': categoria.name,
    'rutaId': rutaId,
    'unidad': unidad,
    'paradaId': paradaId,
    'descripcion': descripcion,
  };

  factory Reporte.fromJson(Map<String, dynamic> json) => Reporte(
    id: json['id'] as String,
    fechaHora: DateTime.parse(json['fechaHora'] as String),
    categoria: CategoriaReporte.values.byName(json['categoria'] as String),
    rutaId: json['rutaId'] as String?,
    unidad: json['unidad'] as String?,
    paradaId: json['paradaId'] as String?,
    descripcion: json['descripcion'] as String,
  );
}

final reportesProvider = NotifierProvider<Reportes, List<Reporte>>(
  Reportes.new,
);

class Reportes extends Notifier<List<Reporte>> {
  static const clave = 'reportes_buzon';
  Future<void> _pendiente = Future.value();

  @override
  List<Reporte> build() {
    final guardado = ref.watch(preferenciasProvider).getString(clave);
    if (guardado == null) return const [];
    try {
      final filas = jsonDecode(guardado) as List<dynamic>;
      final reportes = <Reporte>[];
      for (final fila in filas) {
        try {
          reportes.add(
            Reporte.fromJson(Map<String, dynamic>.from(fila as Map)),
          );
        } on Object {
          // Un registro dañado no impide recuperar los demás.
        }
      }
      return List.unmodifiable(reportes);
    } on Object {
      return const [];
    }
  }

  Future<void> agregar(Reporte reporte) => _guardar(
    (actuales) => actuales.any((r) => r.id == reporte.id)
        ? actuales
        : [reporte, ...actuales],
  );

  Future<void> borrar(String id) =>
      _guardar((actuales) => actuales.where((r) => r.id != id).toList());

  // Serializa escrituras para que borrar y enviar no pierdan registros entre sí.
  Future<void> _guardar(List<Reporte> Function(List<Reporte>) actualizar) {
    final tarea = _pendiente.then((_) async {
      final nuevos = actualizar(state);
      final correcto = await ref
          .read(preferenciasProvider)
          .setString(clave, jsonEncode(nuevos.map((r) => r.toJson()).toList()));
      if (!correcto) throw StateError('No se pudo guardar el reporte');
      state = List.unmodifiable(nuevos);
    });
    _pendiente = tarea.then<void>((_) {}, onError: (Object _, StackTrace _) {});
    return tarea;
  }
}
