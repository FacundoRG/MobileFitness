import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../shared/models/wellness_log.dart';
import '../../shared/widgets/tracker_screen.dart';

import 'hydration_widget_service.dart';

// ==================================================
// CONFIGURACION DEL WIDGET DE HIDRATACION
// ==================================================

class HydrationWidgetScreen extends StatefulWidget {
  const HydrationWidgetScreen({super.key});

  @override
  State<HydrationWidgetScreen> createState() =>
      _HydrationWidgetScreenState();
}

class _HydrationWidgetScreenState
    extends State<HydrationWidgetScreen> {
  final _service =
      HydrationWidgetService.instance;

  late final String? _uid;

  bool _loading = true;
  bool _enabled = false;
  bool _busy = false;
  bool _failed = false;

  static const _blue = Color(0xFF3980CF);

  bool get _authorized =>
      _uid != null &&
          FirebaseAuth.instance.currentUser?.uid ==
              _uid &&
          FirebaseAuth.instance.currentUser
              ?.emailVerified ==
              true;

  Color get _accent =>
      Theme.of(context).brightness ==
          Brightness.dark
          ? const Color(0xFF8DC5FA)
          : _blue;

  @override
  void initState() {
    super.initState();

    _uid = FirebaseAuth.instance.currentUser?.uid;

    _load();
  }

  // ================================================
  // CARGAR PREFERENCIAS
  // ================================================

  Future<void> _load() async {
    final uid = _uid;

    if (!_authorized ||
        uid == null ||
        !_service.supported) {
      setState(() => _loading = false);
      return;
    }

    setState(() {
      _loading = true;
      _failed = false;
    });

    try {
      final enabled =
      await _service.isEnabled(uid);

      if (!mounted || !_authorized) return;

      setState(() {
        _enabled = enabled;
      });
    } catch (_) {
      if (mounted) {
        setState(() => _failed = true);
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  void _message(String text) {
    if (!mounted || !_authorized) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(text)),
    );
  }

  // ================================================
  // ACTIVAR O DESACTIVAR
  // ================================================

  Future<void> _changeVisibility(bool value) async {
    final uid = _uid;

    if (uid == null ||
        !_authorized ||
        _busy) {
      return;
    }

    if (value) {
      final accepted = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text(
            'Mostrar datos de hidratación',
          ),

          content: const Text(
            'La cantidad registrada y tu meta '
                'podrán aparecer en la pantalla '
                'de inicio del dispositivo.\n\n'
                'Otras personas que tengan acceso '
                'al teléfono podrían verlas.\n\n'
                'Puedes desactivar esta opción '
                'en cualquier momento.',
          ),

          actions: [
            TextButton(
              onPressed: () => Navigator.pop(
                dialogContext,
                false,
              ),
              child: const Text('Cancelar'),
            ),

            FilledButton(
              onPressed: () => Navigator.pop(
                dialogContext,
                true,
              ),
              child: const Text('Permitir'),
            ),
          ],
        ),
      );

      if (!mounted ||
          !_authorized ||
          accepted != true) {
        return;
      }
    }

    setState(() => _busy = true);

    try {
      await _service.setEnabled(
        uid: uid,
        enabled: value,
      );

      if (!mounted || !_authorized) return;

      setState(() {
        _enabled = value;
      });

      _message(
        value
            ? 'Widget autorizado. '
            'Esperando los registros confirmados.'
            : 'Se solicitó ocultar '
            'los datos del widget.',
      );
    } catch (_) {
      _message(
        'No se pudo completar la actualización.',
      );

      if (mounted && _authorized) {
        await _load();
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // ================================================
  // SOLICITAR ACTUALIZACION
  // ================================================

  Future<void> _refresh() async {
    if (!_authorized || _busy) return;

    setState(() => _busy = true);

    try {
      await _service.refresh();

      _message(
        'Actualización solicitada. '
            'Se mostrarán los datos confirmados '
            'que estén disponibles.',
      );
    } catch (_) {
      _message(
        'No se pudo actualizar el widget.',
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // ================================================
  // INSTALAR WIDGET
  // ================================================

  Future<void> _pin() async {
    if (!_authorized || _busy) return;

    setState(() => _busy = true);

    try {
      await _service.requestPin();

      _message(
        'Si Android muestra una solicitud, '
            'confirma la instalación del widget.',
      );
    } catch (_) {
      _message(
        'Añade el widget manualmente '
            'desde la pantalla de inicio.',
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // ================================================
  // ABRIR REGISTRO EXISTENTE
  // ================================================

  Future<void> _openHydration() async {
    if (!_authorized || _busy) return;

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => const TrackerScreen(
          kind: LogKind.water,
        ),
      ),
    );

    if (mounted && _authorized && _enabled) {
      await _refresh();
    }
  }

  // ================================================
  // BANNER PRINCIPAL
  // ================================================

  Widget _hero() {
    return Container(
      padding: const EdgeInsets.all(22),

      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),

        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF69B0EC),
            Color(0xFF2868AE),
          ],
        ),
      ),

      child: const Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,

        children: [
          Icon(
            Icons.water_drop_rounded,
            color: Colors.white,
            size: 40,
          ),

          SizedBox(height: 15),

          Text(
            'MOBILEFITNESS HYDRATION',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 10,
              fontWeight: FontWeight.w800,
              letterSpacing: 1,
            ),
          ),

          SizedBox(height: 10),

          Text(
            'Tu hidratación, siempre cerca.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 28,
              height: 1.1,
              fontWeight: FontWeight.w800,
            ),
          ),

          SizedBox(height: 12),

          Text(
            'Consulta tus registros diarios '
                'desde la pantalla de inicio.',
            style: TextStyle(
              color: Colors.white,
              fontSize: 13,
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  // ================================================
  // CONTENIDO PRINCIPAL
  // ================================================

  Widget _content() {
    if (!_authorized) {
      return const Center(
        child: Text(
          'Inicia sesión con una cuenta verificada.',
          textAlign: TextAlign.center,
        ),
      );
    }

    if (!_service.supported) {
      return const Center(
        child: Text(
          'Este widget está disponible en Android.',
        ),
      );
    }

    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    if (_failed) {
      return Center(
        child: FilledButton.icon(
          onPressed: _load,
          icon: const Icon(Icons.refresh_rounded),
          label: const Text('Reintentar'),
        ),
      );
    }

    return Column(
      children: [
        if (_busy)
          LinearProgressIndicator(
            color: _accent,
            minHeight: 3,
          ),

        Expanded(
          child: ListView(
            padding: const EdgeInsets.all(16),

            children: [
              _hero(),

              const SizedBox(height: 20),

              const Text(
                'Privacidad del widget',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                ),
              ),

              const SizedBox(height: 12),

              Card(
                child: SwitchListTile(
                  secondary: Icon(
                    Icons.shield_outlined,
                    color: _accent,
                  ),

                  title: const Text(
                    'Mostrar mi hidratación',
                  ),

                  subtitle: const Text(
                    'Permitir que Android muestre '
                        'mis registros diarios y mi meta.',
                  ),

                  value: _enabled,

                  onChanged: _busy
                      ? null
                      : _changeVisibility,
                ),
              ),

              const SizedBox(height: 14),

              OutlinedButton.icon(
                onPressed: _busy || !_enabled
                    ? null
                    : _refresh,

                icon: const Icon(
                  Icons.refresh_rounded,
                ),

                label: const Text(
                  'Actualizar información',
                ),
              ),

              const SizedBox(height: 10),

              FilledButton.icon(
                style: FilledButton.styleFrom(
                  backgroundColor: _blue,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.all(16),
                ),

                onPressed: _busy ? null : _pin,

                icon: const Icon(
                  Icons.add_rounded,
                ),

                label: const Text(
                  'Añadir a pantalla de inicio',
                ),
              ),

              const SizedBox(height: 10),

              OutlinedButton.icon(
                onPressed:
                _busy ? null : _openHydration,

                icon: const Icon(
                  Icons.water_drop_outlined,
                ),

                label: const Text(
                  'Abrir registro de hidratación',
                ),
              ),

              const SizedBox(height: 20),

              const Card(
                child: ExpansionTile(
                  leading: Icon(
                    Icons.help_outline_rounded,
                  ),

                  title: Text(
                    'Instalación manual',
                  ),

                  childrenPadding:
                  EdgeInsets.all(16),

                  children: [
                    Text(
                      '1. Regresa a la pantalla '
                          'de inicio de Android.\n\n'
                          '2. Mantén pulsado un espacio '
                          'vacío.\n\n'
                          '3. Selecciona Widgets.\n\n'
                          '4. Busca Hidratación MobileFitness.\n\n'
                          '5. Arrastra el widget al lugar '
                          'que prefieras.',
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              const Card(
                child: ExpansionTile(
                  leading: Icon(
                    Icons.lock_outline_rounded,
                  ),

                  title: Text(
                    'Información y privacidad',
                  ),

                  childrenPadding:
                  EdgeInsets.all(16),

                  children: [
                    Text(
                      'Por defecto, el widget no '
                          'muestra información personal.\n\n'
                          'Solo recibe registros confirmados '
                          'por Firestore. Los datos de otro '
                          'día o demasiado antiguos se '
                          'ocultan al actualizar el widget.\n\n'
                          'Android controla los tiempos '
                          'de actualización en segundo plano.\n\n'
                          'No se realizan registros de agua '
                          'directamente desde el widget.',
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<User?>(
      stream: FirebaseAuth.instance.userChanges(),
      initialData: FirebaseAuth.instance.currentUser,

      builder: (context, snapshot) {
        final user = snapshot.data;

        final valid =
            !snapshot.hasError &&
                user?.uid == _uid &&
                user?.emailVerified == true &&
                _authorized;

        return PopScope(
          canPop: !_busy,

          child: Scaffold(
            appBar: AppBar(
              title: const Text(
                'Widget de hidratación',
              ),
            ),

            body: SafeArea(
              top: false,

              child: valid
                  ? _content()
                  : const Center(
                child: Text(
                  'Sesión no disponible.',
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}