import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'core/tema.dart';
import 'core/widgets.dart';
import 'estado.dart';
import 'features/buzon/buzon_page.dart';
import 'features/comun.dart';
import 'features/empresas/empresas_page.dart';
import 'features/mapa/mapa_page.dart';
import 'features/parada/parada_page.dart';
import 'features/parada/paradas_page.dart';
import 'features/ruta/ruta_page.dart';
import 'features/tablero/tablero_page.dart';
import 'features/viaje/viaje_page.dart';
import 'features/viajes/plan_page.dart';

final _router = GoRouter(
  initialLocation: '/mapa',
  routes: [
    StatefulShellRoute.indexedStack(
      builder: (context, state, shell) => _Armazon(shell: shell),
      branches: [
        StatefulShellBranch(routes: [
          GoRoute(path: '/mapa', builder: (_, _) => const MapaPage(), routes: [
            GoRoute(path: 'parada/:id', builder: (_, s) => ParadaPage(paradaId: s.pathParameters['id']!)),
            GoRoute(path: 'ruta/:id', builder: (_, s) => RutaPage(rutaId: s.pathParameters['id']!)),
            GoRoute(path: 'viaje/:id', builder: (_, s) => ViajePage(destinoId: s.pathParameters['id']!)),
            GoRoute(path: 'plan', builder: (_, s) => PlanPage(key: ValueKey(s.uri.query), parametros: s.uri.queryParameters)),
          ]),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/paradas', builder: (_, _) => const ParadasPage(), routes: [
            GoRoute(path: ':id', builder: (_, s) => ParadaPage(paradaId: s.pathParameters['id']!)),
          ]),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/empresas', builder: (_, _) => const EmpresasPage()),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(
            path: '/reportar',
            builder: (_, s) => BuzonPage(
              // La clave fuerza un formulario nuevo cuando se llega con otros datos precargados.
              key: ValueKey(s.uri.query),
              rutaId: s.uri.queryParameters['ruta'],
              unidad: s.uri.queryParameters['unidad'],
              paradaId: s.uri.queryParameters['parada'],
            ),
          ),
        ]),
        StatefulShellBranch(routes: [
          GoRoute(path: '/tablero', builder: (_, _) => const TableroPage()),
        ]),
      ],
    ),
  ],
);

class BusColApp extends ConsumerWidget {
  const BusColApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return MaterialApp.router(
      title: 'BusCol · Transporte suburbano de Colima',
      debugShowCheckedModeBanner: false,
      theme: temaBusCol(Brightness.light),
      darkTheme: temaBusCol(Brightness.dark),
      themeMode: ref.watch(modoTemaProvider),
      routerConfig: _router,
    );
  }
}

/// (ícono, ícono activo, texto corto para móvil, texto largo para escritorio)
const _destinos = [
  (Icons.map_outlined, Icons.map_rounded, 'Mapa', 'Mapa en vivo'),
  (Icons.signpost_outlined, Icons.signpost_rounded, 'Paradas', 'Paradas'),
  (Icons.apartment_outlined, Icons.apartment_rounded, 'Empresas', 'Empresas y terminales'),
  (Icons.flag_outlined, Icons.flag_rounded, 'Reportar', 'Reportes'),
  (Icons.space_dashboard_outlined, Icons.space_dashboard_rounded, 'Operación', 'Panel de operación'),
];

/// Navegación inferior en móvil y barra lateral en pantallas amplias.
class _Armazon extends StatelessWidget {
  const _Armazon({required this.shell});

  final StatefulNavigationShell shell;

  void _ir(int i) => shell.goBranch(i, initialLocation: i == shell.currentIndex);

  @override
  Widget build(BuildContext context) {
    final esquema = Theme.of(context).colorScheme;
    if (MediaQuery.sizeOf(context).width >= Tokens.anchoAmplio) {
      return Scaffold(
        body: Row(children: [
          Container(
            width: 232,
            decoration: BoxDecoration(color: esquema.surface, border: Border(right: BorderSide(color: esquema.outlineVariant))),
            child: _BarraLateral(actual: shell.currentIndex, onIr: _ir),
          ),
          Expanded(child: shell),
        ]),
      );
    }
    return Scaffold(
      body: shell,
      bottomNavigationBar: DecoratedBox(
        decoration: BoxDecoration(border: Border(top: BorderSide(color: esquema.outlineVariant))),
        child: NavigationBar(
          selectedIndex: shell.currentIndex,
          onDestinationSelected: _ir,
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: [
            for (final (icono, activo, corto, _) in _destinos)
              NavigationDestination(icon: Icon(icono), selectedIcon: Icon(activo), label: corto),
          ],
        ),
      ),
    );
  }
}

class _BarraLateral extends ConsumerWidget {
  const _BarraLateral({required this.actual, required this.onIr});

  final int actual;
  final ValueChanged<int> onIr;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Theme.of(context);
    final esquema = t.colorScheme;
    final piloto = ref.watch(configPilotoProvider);
    return SafeArea(
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Padding(padding: EdgeInsets.fromLTRB(20, 20, 20, 4), child: Marca()),
        Padding(
          padding: const EdgeInsets.fromLTRB(58, 0, 20, 20),
          child: Text('Colima, México', style: t.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant)),
        ),
        const EtiquetaSeccion('Menú', padding: EdgeInsets.fromLTRB(20, 4, 20, 6)),
        for (var i = 0; i < _destinos.length; i++)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 1),
            child: Material(
              color: i == actual ? esquema.primaryContainer : Colors.transparent,
              borderRadius: BorderRadius.circular(Tokens.radioControl),
              child: InkWell(
                borderRadius: BorderRadius.circular(Tokens.radioControl),
                onTap: () => onIr(i),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
                  child: Row(children: [
                    Icon(i == actual ? _destinos[i].$2 : _destinos[i].$1, size: 20,
                        color: i == actual ? esquema.onPrimaryContainer : esquema.onSurfaceVariant),
                    const SizedBox(width: 12),
                    Text(
                      _destinos[i].$4,
                      style: t.textTheme.labelLarge?.copyWith(
                        color: i == actual ? esquema.onPrimaryContainer : esquema.onSurface,
                        fontWeight: i == actual ? FontWeight.w600 : FontWeight.w500,
                      ),
                    ),
                  ]),
                ),
              ),
            ),
          ),
        const Spacer(),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: esquema.surfaceContainerLow,
              borderRadius: BorderRadius.circular(Tokens.radioControl),
              border: Border.all(color: esquema.outlineVariant),
            ),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              const AvisoSimulado(compacto: true),
              const SizedBox(height: 8),
              Text(
                piloto == null
                    ? 'Ubicaciones de ejemplo hasta conectar el GPS de la concesionaria.'
                    : 'GPS real de celulares en ${piloto.rutas.length == 1 ? 'la ruta' : 'las rutas'} del piloto; el resto sigue simulado.',
                style: t.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant),
              ),
            ]),
          ),
        ),
        const Divider(),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 8, 8),
          child: Row(children: [
            Text('Prototipo v0.2', style: t.textTheme.bodySmall?.copyWith(color: esquema.onSurfaceVariant)),
            const Spacer(),
            const BotonTema(),
          ]),
        ),
      ]),
    );
  }
}
