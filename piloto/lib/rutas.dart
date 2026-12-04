import 'package:flutter/material.dart';

/// Rutas en las que puede ir el celular del piloto. Los id y colores son los mismos de la app de
/// pasajeros (app/assets/data/rutas.json y rutas_foraneas.json), para que lo reconozca sola.
class RutaPiloto {
  const RutaPiloto(this.id, this.nombre, this.sale, this.color);
  final String id;
  final String nombre;
  final String sale;
  final Color color;
}

const rutasPiloto = [
  RutaPiloto('comala', 'Comala', 'Los Rojos', Color(0xFF0E7C86)),
  RutaPiloto('coquimatlan', 'Coquimatlán', 'Los Rojos', Color(0xFF3F7A3A)),
  RutaPiloto('cuauhtemoc', 'Cuauhtémoc', 'Los Rojos', Color(0xFF7A6A12)),
  RutaPiloto('tecoman', 'Tecomán', 'Los Rojos', Color(0xFFB0472A)),
  RutaPiloto('manzanillo', 'Manzanillo', 'Los Rojos', Color(0xFF9B2F62)),
  RutaPiloto('minatitlan', 'Minatitlán', 'Los Rojos', Color(0xFF6447A6)),
  RutaPiloto('ixtlahuacan', 'Ixtlahuacán', 'Los Rojos', Color(0xFF4B5563)),
  RutaPiloto('villa_de_alvarez', 'Villa de Álvarez', 'Urbano', Color(0xFF2557B8)),
  RutaPiloto('foranea_guadalajara', 'Guadalajara', 'Central Foránea', Color(0xFF1D3F8F)),
  RutaPiloto('foranea_manzanillo', 'Manzanillo (autopista)', 'Central Foránea', Color(0xFF0B6E69)),
  RutaPiloto('foranea_cd_guzman', 'Ciudad Guzmán', 'Central Foránea', Color(0xFF8A4B08)),
];

RutaPiloto? rutaPiloto(String id) => rutasPiloto.where((r) => r.id == id).firstOrNull;

/// Identificador que se manda al servidor: `buscol-<ruta>-<unidad>`. La app de pasajeros saca de
/// aquí la ruta, así que no hay que dar de alta cada celular a mano.
String identificador(String rutaId, int unidad) => 'buscol-$rutaId-${unidad.toString().padLeft(2, '0')}';

/// Lo contrario: de "buscol-comala-01" a ("comala", 1).
(String, int)? leerIdentificador(String id) {
  final m = RegExp(r'^buscol-(.+)-(\d{1,3})$').firstMatch(id);
  return m == null ? null : (m.group(1)!, int.parse(m.group(2)!));
}
