import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';

import '../organization/private_collection.dart';

import 'outdoor_models.dart';
import 'outdoor_route_artwork.dart';

// ==================================================
// ESTADOS DE ACTIVIDAD
// ==================================================

enum _OutdoorMode {
  idle,
  recording,
  paused,
}

// ==================================================
// MOBILEFITNESS OUTDOOR
// ==================================================

class OutdoorScreen extends StatefulWidget {
  final WidgetBuilder? legacyBuilder;

  const OutdoorScreen({
    super.key,
    this.legacyBuilder,
  });

  @override
  State<OutdoorScreen> createState() =>
      _OutdoorScreenState();
}

class _OutdoorScreenState
    extends State<OutdoorScreen>
    with WidgetsBindingObserver {
  static const _green = Color(0xFF328A78);

  // Limites de la primera version local.

  static const _maxSessions = 20;

  final _auth = FirebaseAuth.instance;

  final _stopwatch = Stopwatch();

  late final String? _uid;

  PrivateCollectionStore<OutdoorSession>? _store;

  StreamSubscription<User?>? _authSubscription;

  StreamSubscription<Position>? _gpsSubscription;

  Timer? _ticker;

  List<OutdoorSession> _history = [];

  OutdoorSport _sport = OutdoorSport.walking;

  _OutdoorMode _mode = _OutdoorMode.idle;

  OutdoorTrace? _trace;

  DateTime? _startedAt;

  DateTime? _segmentStartedAt;

  int _generation = 0;

  bool _loading = true;

  bool _busy = false;

  bool _failed = false;

  bool _invalidSession = false;

  String _gpsStatus =
      'Selecciona una actividad para comenzar.';

  double? _lastAccuracy;

  // ================================================
  // PROPIEDADES DE LA INTERFAZ
  // ================================================

  bool get _authorized =>
      !_invalidSession &&
          _uid != null &&
          _auth.currentUser?.uid == _uid &&
          _auth.currentUser?.emailVerified == true;

  bool get _dark =>
      Theme.of(context).brightness ==
          Brightness.dark;

  bool get _recording =>
      _mode == _OutdoorMode.recording;

  bool get _hasDraft =>
      _mode != _OutdoorMode.idle;

  bool get _foregroundApp {
    final state =
        WidgetsBinding.instance.lifecycleState;

    return state == null ||
        state == AppLifecycleState.resumed;
  }

  Color get _accent => _dark
      ? const Color(0xFF80D5BD)
      : _green;

  Color get _surface =>
      Theme.of(context).colorScheme.surface;

  Color get _muted =>
      Theme.of(context)
          .colorScheme
          .onSurfaceVariant;

  Color get _textColor =>
      Theme.of(context).colorScheme.onSurface;

  int get _seconds =>
      _stopwatch.elapsed.inSeconds;

  double get _meters =>
      _trace?.meters ?? 0;

  // ================================================
  // INICIALIZACION
  // ================================================

  @override
  void initState() {
    super.initState();

    WidgetsBinding.instance.addObserver(this);

    _uid = _auth.currentUser?.uid;

    final uid = _uid;

    if (uid != null) {
      _store =
          PrivateCollectionStore<OutdoorSession>(
            uid: uid,
            namespace: 'outdoor_sessions',
            decode: OutdoorSession.fromMap,
            encode: (session) => session.toMap(),
          );
    }

    _authSubscription =
        _auth.userChanges().listen((user) {
          if (!mounted) return;

          if (user?.uid != _uid ||
              user?.emailVerified != true) {
            _stopTracking();

            setState(() {
              _invalidSession = true;

              _history = [];

              _clearDraft();
            });
          }
        });

    unawaited(_loadHistory());
  }

  Future<void> _loadHistory() async {
    final store = _store;

    if (!_authorized || store == null) {
      if (mounted) {
        setState(() => _loading = false);
      }

      return;
    }

    setState(() {
      _loading = true;
      _failed = false;
    });

    try {
      final history = await store.load();

      if (!mounted || !_authorized) return;

      history.sort(
            (a, b) => b.startedAt.compareTo(
          a.startedAt,
        ),
      );

      setState(() {
        _history = history;
      });
    } catch (_) {
      if (mounted && _authorized) {
        setState(() {
          _failed = true;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  void _message(String message) {
    if (!mounted || !_authorized) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  // ================================================
  // CICLO DE VIDA Y PRIVACIDAD
  // ================================================

  @override
  void didChangeAppLifecycleState(
      AppLifecycleState state,
      ) {
    if (state != AppLifecycleState.resumed &&
        _recording) {
      _pause(
        reason:
        'Actividad pausada al salir '
            'de la aplicación.',
      );
    }
  }

  // ================================================
  // PERMISOS DE UBICACION
  // ================================================

  Future<bool> _checkLocationPermission() async {
    final enabled =
    await Geolocator.isLocationServiceEnabled();

    if (!enabled) {
      _message(
        'Activa la ubicación GPS de tu dispositivo.',
      );

      return false;
    }

    var permission =
    await Geolocator.checkPermission();

    if (permission == LocationPermission.denied) {
      permission =
      await Geolocator.requestPermission();
    }

    if (permission ==
        LocationPermission.deniedForever) {
      _message(
        'Habilita el permiso de ubicación '
            'desde los ajustes de Android.',
      );

      return false;
    }

    if (permission != LocationPermission.whileInUse &&
        permission != LocationPermission.always) {
      _message(
        'Necesitamos permiso de ubicación '
            'para registrar el recorrido.',
      );

      return false;
    }

    final accuracy =
    await Geolocator.getLocationAccuracy();

    if (accuracy == LocationAccuracyStatus.reduced) {
      _message(
        'Activa la ubicación precisa para '
            'poder medir el recorrido.',
      );

      return false;
    }

    return true;
  }

  Future<void> _openDeviceSettings({
    required bool location,
  }) async {
    try {
      final opened = location
          ? await Geolocator.openLocationSettings()
          : await Geolocator.openAppSettings();

      if (!opened) {
        _message(
          'Abre manualmente los ajustes de Android.',
        );
      }
    } catch (_) {
      _message(
        'No se pudieron abrir los ajustes.',
      );
    }
  }

  // ================================================
  // INICIAR O REANUDAR
  // ================================================

  Future<void> _start() async {
    if (!_authorized ||
        _loading ||
        _busy ||
        _failed ||
        _recording) {
      return;
    }

    if (!_hasDraft &&
        _history.length >= _maxSessions) {
      _message(
        'El historial está lleno. '
            'Elimina alguna actividad antes de comenzar.',
      );

      return;
    }

    if (_trace?.isFull == true) {
      _message(
        'El recorrido alcanzó su límite. '
            'Guarda la actividad antes de continuar.',
      );

      return;
    }

    setState(() {
      _busy = true;
    });

    try {
      final permitted =
      await _checkLocationPermission();

      if (!mounted ||
          !_authorized ||
          !permitted) {
        return;
      }

      if (!_foregroundApp) {
        _message(
          'Vuelve al módulo para iniciar '
              'el seguimiento.',
        );

        return;
      }

      final now = DateTime.now();

      if (!_hasDraft) {
        _trace = OutdoorTrace(
          sport: _sport,
        );

        _startedAt = now;

        _stopwatch.reset();
      }

      _segmentStartedAt = now;

      final generation = ++_generation;

      setState(() {
        _mode = _OutdoorMode.recording;

        _lastAccuracy = null;

        _gpsStatus =
        'Buscando una señal GPS precisa...';
      });

      _stopwatch.start();

      _ticker?.cancel();

      _ticker = Timer.periodic(
        const Duration(seconds: 1),
            (_) {
          if (!mounted ||
              !_recording ||
              !_authorized) {
            return;
          }

          setState(() {});
        },
      );

      const settings = LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 0,
      );

      _gpsSubscription =
          Geolocator.getPositionStream(
            locationSettings: settings,
          ).listen(
                (position) {
              if (generation != _generation) {
                return;
              }

              _onPosition(position);
            },

            onError: (
                Object error,
                StackTrace stack,
                ) {
              if (generation != _generation ||
                  !mounted) {
                return;
              }

              _pause(
                reason:
                'Se interrumpió la señal GPS. '
                    'Puedes reanudar la actividad.',
              );
            },

            onDone: () {
              if (generation != _generation ||
                  !mounted) {
                return;
              }

              _pause(
                reason:
                'Finalizó la conexión GPS.',
              );
            },
          );
    } catch (_) {
      if (_recording) {
        _pause(
          reason:
          'No se pudo iniciar el seguimiento.',
        );
      } else {
        _message(
          'No se pudo acceder a la ubicación.',
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  // ================================================
  // RECIBIR COORDENADAS GPS
  // ================================================

  void _onPosition(Position position) {
    final trace = _trace;

    if (!mounted ||
        !_authorized ||
        !_recording ||
        !_foregroundApp ||
        trace == null) {
      return;
    }

    final now = DateTime.now();

    final age =
    now.difference(position.timestamp);

    final segmentStart = _segmentStartedAt;

    // No utilizar ubicaciones antiguas
    // almacenadas por el dispositivo.

    if (age > const Duration(seconds: 20) ||
        age < const Duration(seconds: -5) ||
        (segmentStart != null &&
            position.timestamp.isBefore(
              segmentStart,
            ))) {
      setState(() {
        _gpsStatus =
        'Esperando una ubicación actual.';
      });

      return;
    }

    try {
      final point = OutdoorPoint(
        latitude: position.latitude,
        longitude: position.longitude,
        accuracy: position.accuracy,
        time: position.timestamp,
      );

      final result = trace.add(point);

      setState(() {
        _lastAccuracy = position.accuracy;

        _gpsStatus = switch (result) {
          OutdoorPointResult.accepted =>
          'Recorrido GPS activo',

          OutdoorPointResult.inaccurate =>
          'Esperando una señal más precisa',

          OutdoorPointResult.tooClose =>
          'GPS activo · Sin desplazamiento suficiente',

          OutdoorPointResult.invalidTime =>
          'Esperando una nueva coordenada',

          OutdoorPointResult.unrealisticJump =>
          'Coordenada imprecisa descartada',

          OutdoorPointResult.limitReached =>
          'Límite del recorrido alcanzado',
        };
      });

      if (trace.isFull) {
        _pause(
          reason:
          'Límite de puntos alcanzado. '
              'Guarda tu actividad.',
        );
      }
    } catch (_) {
      setState(() {
        _gpsStatus =
        'Se descartó una coordenada no válida.';
      });
    }
  }

  // ================================================
  // DETENER SEGUIMIENTO
  // ================================================

  void _stopTracking() {
    // Invalidar los callbacks que pertenezcan
    // a una suscripcion anterior.

    _generation++;

    final subscription = _gpsSubscription;

    _gpsSubscription = null;

    if (subscription != null) {
      unawaited(
        subscription.cancel().catchError(
              (Object error) {},
        ),
      );
    }

    _ticker?.cancel();

    _ticker = null;

    _stopwatch.stop();

    _segmentStartedAt = null;
  }

  void _pause({
    String? reason,
  }) {
    if (!_recording || !mounted) return;

    _stopTracking();

    _trace?.breakSegment();

    setState(() {
      _mode = _OutdoorMode.paused;

      _gpsStatus =
          reason ?? 'Actividad pausada.';
    });
  }

  void _clearDraft() {
    _trace = null;

    _startedAt = null;

    _segmentStartedAt = null;

    _lastAccuracy = null;

    _stopwatch
      ..stop()
      ..reset();

    _mode = _OutdoorMode.idle;

    _gpsStatus =
    'Selecciona una actividad para comenzar.';
  }

  // ================================================
  // GUARDAR ACTIVIDAD
  // ================================================

  Future<void> _finish() async {
    final store = _store;

    if (!_authorized ||
        _busy ||
        !_hasDraft ||
        store == null) {
      return;
    }

    if (_recording) {
      _pause();
    }

    final trace = _trace;
    final startedAt = _startedAt;

    if (trace == null ||
        startedAt == null ||
        trace.pointCount == 0 ||
        _seconds < 1) {
      _message(
        'Todavía no tenemos suficientes '
            'datos GPS para guardar.',
      );

      return;
    }

    if (_history.length >= _maxSessions) {
      _message(
        'El historial está lleno.',
      );

      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text(
            'Guardar actividad',
          ),
          content: Text(
            '${_sport.label}\n\n'
                'Distancia: '
                '${(_meters / 1000).toStringAsFixed(2)} km\n'
                'Tiempo activo: '
                '${outdoorDuration(_seconds)}\n\n'
                'El recorrido se guardará '
                'privadamente en este dispositivo.',
          ),
          actions: [
            TextButton(
              onPressed: () =>
                  Navigator.pop(
                    dialogContext,
                    false,
                  ),
              child: const Text('Cancelar'),
            ),

            FilledButton(
              onPressed: () =>
                  Navigator.pop(
                    dialogContext,
                    true,
                  ),
              child: const Text('Guardar'),
            ),
          ],
        );
      },
    );

    if (!mounted ||
        !_authorized ||
        confirmed != true ||
        _busy) {
      return;
    }

    setState(() {
      _busy = true;
    });

    try {
      var timestamp =
          startedAt.microsecondsSinceEpoch;

      while (_history.any(
            (item) => item.id == 'outdoor_$timestamp',
      )) {
        timestamp++;
      }

      final session = OutdoorSession(
        id: 'outdoor_$timestamp',
        sport: _sport,
        startedAt: startedAt,
        activeSeconds: _seconds,
        points: trace.points,
      );

      final updated = [
        session,
        ..._history,
      ];

      await store.save(updated);

      if (!mounted || !_authorized) return;

      setState(() {
        _history = updated;

        _clearDraft();
      });

      _message(
        'Actividad guardada correctamente.',
      );
    } catch (_) {
      _message(
        'No se pudo guardar la actividad. '
            'Tu recorrido permanece pausado.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  // ================================================
  // DESCARTAR ACTIVIDAD SIN GUARDAR
  // ================================================

  Future<void> _discard() async {
    if (!_hasDraft ||
        _busy ||
        !_authorized) {
      return;
    }

    if (_recording) {
      _pause();
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'Descartar recorrido',
        ),
        content: const Text(
          'La actividad actual no se guardará. '
              '¿Quieres descartarla?',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(
                  dialogContext,
                  false,
                ),
            child: const Text('Cancelar'),
          ),

          FilledButton(
            onPressed: () =>
                Navigator.pop(
                  dialogContext,
                  true,
                ),
            child: const Text('Descartar'),
          ),
        ],
      ),
    );

    if (!mounted ||
        !_authorized ||
        confirmed != true) {
      return;
    }

    _stopTracking();

    setState(_clearDraft);
  }

  // ================================================
  // ELIMINAR ACTIVIDAD DEL HISTORIAL
  // ================================================

  Future<void> _delete(
      OutdoorSession session,
      ) async {
    final store = _store;

    if (!_authorized ||
        _busy ||
        _hasDraft ||
        store == null) {
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'Eliminar actividad',
        ),
        content: const Text(
          'Se eliminará el recorrido y sus '
              'estadísticas del historial local.',
        ),
        actions: [
          TextButton(
            onPressed: () =>
                Navigator.pop(
                  dialogContext,
                  false,
                ),
            child: const Text('Cancelar'),
          ),

          FilledButton(
            onPressed: () =>
                Navigator.pop(
                  dialogContext,
                  true,
                ),
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (!mounted ||
        !_authorized ||
        confirmed != true ||
        _busy ||
        _hasDraft) {
      return;
    }

    setState(() {
      _busy = true;
    });

    try {
      final updated = _history
          .where(
            (item) => item.id != session.id,
      )
          .toList();

      await store.save(updated);

      if (!mounted || !_authorized) return;

      setState(() {
        _history = updated;
      });

      _message('Actividad eliminada.');
    } catch (_) {
      _message(
        'No se pudo eliminar la actividad.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  // ================================================
  // CONTADOR DE PASOS ANTERIOR
  // ================================================

  Future<void> _openLegacy() async {
    final builder = widget.legacyBuilder;

    if (builder == null ||
        !_authorized ||
        _hasDraft ||
        _busy) {
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: builder,
      ),
    );
  }

  // ================================================
  // ICONOS DE DEPORTES
  // ================================================

  IconData _sportIcon(OutdoorSport sport) {
    return switch (sport) {
      OutdoorSport.walking =>
      Icons.directions_walk_rounded,

      OutdoorSport.running =>
      Icons.directions_run_rounded,

      OutdoorSport.cycling =>
      Icons.directions_bike_rounded,
    };
  }

  Color _sportColor(OutdoorSport sport) {
    return switch (sport) {
      OutdoorSport.walking =>
      const Color(0xFF328A78),

      OutdoorSport.running =>
      const Color(0xFFD18B4A),

      OutdoorSport.cycling =>
      const Color(0xFF3980CF),
    };
  }

  // ================================================
  // ENCABEZADO PRINCIPAL
  // ================================================

  Widget _hero() {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF3C9986),
            Color(0xFF245F54),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: _green.withValues(
              alpha: 0.18,
            ),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Stack(
        children: [
          const Positioned.fill(
            child: CustomPaint(
              painter: _OutdoorLandscape(),
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Text(
                        'MOBILEFITNESS OUTDOOR',
                        style: TextStyle(
                          color: Colors.white70,
                          fontSize: 10,
                          letterSpacing: 1,
                          fontWeight: FontWeight.w800,
                        ),
                      ),

                      SizedBox(height: 12),

                      Text(
                        'El mundo te espera.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 28,
                          height: 1.1,
                          fontWeight: FontWeight.w800,
                        ),
                      ),

                      SizedBox(height: 10),

                      Text(
                        'Descubre nuevos caminos '
                            'a tu ritmo.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 12),

                Container(
                  width: 65,
                  height: 65,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(
                      alpha: 0.15,
                    ),
                    borderRadius:
                    BorderRadius.circular(21),
                  ),
                  child: Icon(
                    _sportIcon(_sport),
                    color: Colors.white,
                    size: 40,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ================================================
  // TITULOS
  // ================================================

  Widget _section(
      String title, {
        String? subtitle,
      }) {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: _textColor,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),

        if (subtitle != null) ...[
          const SizedBox(height: 6),

          Text(
            subtitle,
            style: TextStyle(
              color: _muted,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
      ],
    );
  }

  // ================================================
  // SELECCION DE ACTIVIDAD
  // ================================================

  Widget _sportCard(OutdoorSport sport) {
    final selected = _sport == sport;

    final color = _sportColor(sport);

    return Material(
      color: selected
          ? const Color(0xFF287B6E)
          : _surface,
      borderRadius: BorderRadius.circular(19),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: _hasDraft || _busy
            ? null
            : () {
          setState(() {
            _sport = sport;
          });
        },

        child: Padding(
          padding: const EdgeInsets.symmetric(
            vertical: 18,
            horizontal: 6,
          ),
          child: Column(
            children: [
              Icon(
                _sportIcon(sport),
                size: 31,
                color: selected
                    ? Colors.white
                    : _dark
                    ? Color.lerp(
                  color,
                  Colors.white,
                  0.45,
                )
                    : color,
              ),

              const SizedBox(height: 9),

              Text(
                sport.label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: selected
                      ? Colors.white
                      : _textColor,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),

              const SizedBox(height: 7),

              Icon(
                selected
                    ? Icons.check_circle_rounded
                    : Icons.circle_outlined,
                size: 15,
                color: selected
                    ? Colors.white
                    : _muted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _sportSelector() {
    return LayoutBuilder(
      builder: (context, constraints) {
        final largeText =
            MediaQuery.textScalerOf(context)
                .scale(16) > 21;

        if (largeText ||
            constraints.maxWidth < 270) {
          return Column(
            crossAxisAlignment:
            CrossAxisAlignment.stretch,
            children: [
              for (final sport
              in OutdoorSport.values)
                Padding(
                  padding:
                  const EdgeInsets.only(
                    bottom: 8,
                  ),
                  child: _sportCard(sport),
                ),
            ],
          );
        }

        return Row(
          children: [
            for (final sport
            in OutdoorSport.values)
              Expanded(
                child: Padding(
                  padding:
                  const EdgeInsets.symmetric(
                    horizontal: 3,
                  ),
                  child: _sportCard(sport),
                ),
              ),
          ],
        );
      },
    );
  }

  // ================================================
  // ESTADO DE SEÑAL GPS
  // ================================================

  Widget _statusCard() {
    final accuracy = _lastAccuracy;

    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _accent.withValues(
          alpha: 0.10,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          Icon(
            _recording
                ? Icons.gps_fixed_rounded
                : Icons.location_searching_rounded,
            color: _accent,
            size: 27,
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  _gpsStatus,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),

                if (accuracy != null) ...[
                  const SizedBox(height: 6),

                  Text(
                    'Precisión GPS estimada: '
                        '±${accuracy.toStringAsFixed(0)} m',
                    style: TextStyle(
                      color: _muted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ================================================
  // INDICADORES DE ACTIVIDAD
  // ================================================

  Widget _metric({
    required String title,
    required String value,
    required String unit,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            color: _accent,
            size: 25,
          ),

          const SizedBox(height: 10),

          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              style: TextStyle(
                color: _textColor,
                fontSize: 25,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),

          const SizedBox(height: 5),

          Text(
            unit,
            style: TextStyle(
              color: _accent,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),

          const SizedBox(height: 5),

          Text(
            title,
            style: TextStyle(
              color: _muted,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _metrics({
    required double meters,
    required int seconds,
  }) {
    final cards = [
      _metric(
        title: 'Distancia',
        value: (meters / 1000)
            .toStringAsFixed(2),
        unit: 'km',
        icon: Icons.route_rounded,
      ),

      _metric(
        title: 'Tiempo activo',
        value: outdoorDuration(seconds),
        unit: 'h:min:s',
        icon: Icons.timer_outlined,
      ),

      _metric(
        title: 'Velocidad media',
        value: outdoorAverageSpeed(
          meters,
          seconds,
        ).toStringAsFixed(1),
        unit: 'km/h',
        icon: Icons.speed_rounded,
      ),

      _metric(
        title: 'Ritmo medio',
        value: outdoorPace(
          meters,
          seconds,
        ),
        unit: 'min/km',
        icon: Icons.av_timer_rounded,
      ),
    ];

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns =
        constraints.maxWidth < 240
            ? 1
            : 2;

        final width =
            (constraints.maxWidth -
                (columns - 1) * 9) /
                columns;

        return Wrap(
          spacing: 9,
          runSpacing: 9,
          children: [
            for (final card in cards)
              SizedBox(
                width: width,
                child: card,
              ),
          ],
        );
      },
    );
  }

  // ================================================
  // BOTONES DE CONTROL
  // ================================================

  Widget _primaryButton({
    required String title,
    required IconData icon,
    required VoidCallback? onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      child: FilledButton.icon(
        style: FilledButton.styleFrom(
          backgroundColor:
          const Color(0xFF287B6E),
          foregroundColor: Colors.white,
          padding: const EdgeInsets.all(16),
        ),

        onPressed: onPressed,

        icon: Icon(icon),

        label: Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
    );
  }

  Widget _controls() {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.stretch,
      children: [
        if (!_hasDraft)
          _primaryButton(
            title: 'Iniciar actividad',
            icon: Icons.play_arrow_rounded,
            onPressed: _busy ? null : _start,
          ),

        if (_recording)
          _primaryButton(
            title: 'Pausar actividad',
            icon: Icons.pause_rounded,
            onPressed: _busy
                ? null
                : () => _pause(),
          ),

        if (_mode == _OutdoorMode.paused)
          _primaryButton(
            title: 'Reanudar actividad',
            icon: Icons.play_arrow_rounded,
            onPressed: _busy ||
                _trace?.isFull == true
                ? null
                : _start,
          ),

        if (_hasDraft) ...[
          const SizedBox(height: 10),

          OutlinedButton.icon(
            onPressed: _busy ? null : _finish,
            icon: const Icon(
              Icons.flag_rounded,
            ),
            label: const Text(
              'Finalizar y guardar',
            ),
          ),

          const SizedBox(height: 8),

          TextButton.icon(
            onPressed: _busy ? null : _discard,

            style: TextButton.styleFrom(
              foregroundColor:
              Theme.of(context)
                  .colorScheme
                  .error,
            ),

            icon: const Icon(
              Icons.close_rounded,
            ),

            label: const Text(
              'Descartar actividad',
            ),
          ),
        ],
      ],
    );
  }

  // ================================================
  // RESUMEN DEL HISTORIAL
  // ================================================

  Widget _historySummary() {
    final totalDistance =
    _history.fold<double>(
      0,
          (sum, session) =>
      sum + session.distanceMeters,
    );

    final totalSeconds =
    _history.fold<int>(
      0,
          (sum, session) =>
      sum + session.activeSeconds,
    );

    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: _accent.withValues(
          alpha: 0.10,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.insights_rounded,
                color: _accent,
                size: 29,
              ),

              const SizedBox(width: 10),

              const Expanded(
                child: Text(
                  'Mis actividades guardadas',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),

          const SizedBox(height: 15),

          Text(
            '${_history.length} actividades',
            style: TextStyle(
              color: _textColor,
              fontSize: 17,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 8),

          Text(
            '${(totalDistance / 1000).toStringAsFixed(2)} '
                'km acumulados',
          ),

          const SizedBox(height: 5),

          Text(
            'Tiempo total: '
                '${outdoorDuration(totalSeconds)}',
          ),
        ],
      ),
    );
  }

  // ================================================
  // ACTIVIDAD ANTERIOR
  // ================================================

  Widget _historyCard(
      OutdoorSession session,
      ) {
    final color = _sportColor(
      session.sport,
    );

    return Card(
      key: ValueKey(session.id),
      margin: const EdgeInsets.only(
        bottom: 10,
      ),
      child: ExpansionTile(
        tilePadding:
        const EdgeInsets.all(12),

        childrenPadding:
        const EdgeInsets.fromLTRB(
          14, 0, 14, 14,
        ),

        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color.withValues(
              alpha: 0.13,
            ),
            borderRadius:
            BorderRadius.circular(14),
          ),
          child: Icon(
            _sportIcon(session.sport),
            color: _dark
                ? Color.lerp(
              color,
              Colors.white,
              0.4,
            )
                : color,
          ),
        ),

        title: Text(
          session.sport.label,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
          ),
        ),

        subtitle: Text(
          '${outdoorDateLabel(session.startedAt)}\n'
              '${session.distanceKm.toStringAsFixed(2)} km'
              ' · ${session.durationLabel}',
        ),

        children: [
          OutdoorRouteArtwork(
            points: session.points,
          ),

          const SizedBox(height: 14),

          _metrics(
            meters: session.distanceMeters,
            seconds: session.activeSeconds,
          ),

          const SizedBox(height: 12),

          TextButton.icon(
            onPressed: _busy || _hasDraft
                ? null
                : () => _delete(session),

            style: TextButton.styleFrom(
              foregroundColor:
              Theme.of(context)
                  .colorScheme
                  .error,
            ),

            icon: const Icon(
              Icons.delete_outline_rounded,
            ),

            label: const Text(
              'Eliminar actividad',
            ),
          ),
        ],
      ),
    );
  }

  // ================================================
  // ESTADOS DE CARGA Y ERROR
  // ================================================

  Widget _notice(
      IconData icon,
      String title,
      String description, {
        Widget? action,
      }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(26),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: _accent,
              size: 47,
            ),

            const SizedBox(height: 18),

            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge,
            ),

            const SizedBox(height: 10),

            Text(
              description,
              textAlign: TextAlign.center,
            ),

            if (action != null) ...[
              const SizedBox(height: 18),
              action,
            ],
          ],
        ),
      ),
    );
  }

  // ================================================
  // CONTENIDO PRINCIPAL
  // ================================================

  Widget _body() {
    if (!_authorized) {
      return _notice(
        Icons.lock_outline_rounded,
        'Sesión no disponible',
        'Inicia sesión con una cuenta verificada.',
      );
    }

    if (_loading) {
      return Center(
        child: CircularProgressIndicator(
          color: _accent,
        ),
      );
    }

    if (_failed) {
      return _notice(
        Icons.error_outline_rounded,
        'No se pudo recuperar tu historial',
        'Los datos existentes no serán '
            'sobrescritos.',

        action: FilledButton.icon(
          onPressed: _loadHistory,
          icon: const Icon(
            Icons.refresh_rounded,
          ),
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
          child: AbsorbPointer(
            absorbing: _busy,
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _hero(),

                const SizedBox(height: 21),

                _section(
                  'Elige tu actividad',
                  subtitle:
                  'Camina, corre o pedalea '
                      'a tu ritmo.',
                ),

                const SizedBox(height: 13),

                _sportSelector(),

                const SizedBox(height: 18),

                _statusCard(),

                const SizedBox(height: 15),

                OutdoorRouteArtwork(
                  points:
                  _trace?.points ??
                      const <OutdoorPoint>[],
                ),

                const SizedBox(height: 16),

                _metrics(
                  meters: _meters,
                  seconds: _seconds,
                ),

                const SizedBox(height: 18),

                _controls(),

                const SizedBox(height: 12),

                if (_hasDraft)
                  Text(
                    'Guarda o descarta tu recorrido '
                        'antes de salir del módulo. '
                        'El seguimiento se pausa si '
                        'bloqueas el teléfono.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _muted,
                      fontSize: 12,
                      height: 1.5,
                    ),
                  ),

                if (!_hasDraft) ...[
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 6,
                    runSpacing: 5,
                    children: [
                      TextButton.icon(
                        onPressed: () =>
                            _openDeviceSettings(
                              location: true,
                            ),
                        icon: const Icon(
                          Icons.gps_fixed_rounded,
                        ),
                        label: const Text(
                          'Ajustes GPS',
                        ),
                      ),

                      TextButton.icon(
                        onPressed: () =>
                            _openDeviceSettings(
                              location: false,
                            ),
                        icon: const Icon(
                          Icons.settings_outlined,
                        ),
                        label: const Text(
                          'Permisos',
                        ),
                      ),
                    ],
                  ),

                  if (widget.legacyBuilder != null)
                    OutlinedButton.icon(
                      onPressed: _openLegacy,
                      icon: const Icon(
                        Icons.directions_walk_rounded,
                      ),
                      label: const Text(
                        'Mi contador de pasos',
                      ),
                    ),
                ],

                const SizedBox(height: 23),

                _section(
                  'Mi historial',
                  subtitle:
                  '${_history.length}/$_maxSessions '
                      'actividades almacenadas.',
                ),

                const SizedBox(height: 13),

                _historySummary(),

                const SizedBox(height: 15),

                if (_history.isEmpty)
                  Card(
                    child: Padding(
                      padding:
                      const EdgeInsets.all(24),
                      child: Column(
                        children: [
                          Icon(
                            Icons.history_rounded,
                            color: _accent,
                            size: 42,
                          ),

                          const SizedBox(height: 12),

                          const Text(
                            'Todavía no tienes recorridos',
                            textAlign:
                            TextAlign.center,
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                            ),
                          ),

                          const SizedBox(height: 7),

                          const Text(
                            'Tus actividades guardadas '
                                'aparecerán aquí.',
                            textAlign:
                            TextAlign.center,
                          ),
                        ],
                      ),
                    ),
                  ),

                for (final session in _history)
                  _historyCard(session),

                const SizedBox(height: 20),

                Text(
                  'Tus recorridos se guardan '
                      'localmente y no se publican '
                      'en la comunidad.\n\n'
                      'La distancia y velocidad son '
                      'estimaciones del GPS. '
                      'Mantén la atención en tu entorno '
                      'y evita utilizar el teléfono '
                      'mientras conduces o pedaleas.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _muted,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy && !_hasDraft,
      child: Scaffold(
        backgroundColor: _dark
            ? const Color(0xFF15221E)
            : const Color(0xFFF0F6F4),

        appBar: AppBar(
          title: const Text(
            'Actividades al aire libre',
          ),

          actions: [
            if (widget.legacyBuilder != null)
              IconButton(
                tooltip: 'Contador de pasos',
                onPressed: !_authorized ||
                    _busy ||
                    _hasDraft
                    ? null
                    : _openLegacy,
                icon: const Icon(
                  Icons.directions_walk_rounded,
                ),
              ),
          ],
        ),

        body: SafeArea(
          top: false,
          child: _body(),
        ),
      ),
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);

    _stopTracking();

    unawaited(
      _authSubscription?.cancel(),
    );

    super.dispose();
  }
}

// ==================================================
// ILUSTRACION DEL ENCABEZADO
// ==================================================

class _OutdoorLandscape extends CustomPainter {
  const _OutdoorLandscape();

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final w = size.width;
    final h = size.height;

    canvas.drawCircle(
      Offset(w * 0.80, h * 0.25),
      w * 0.065,
      Paint()
        ..color = const Color(0xFFF7D59A)
            .withValues(alpha: 0.45),
    );

    final mountains = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.82)
      ..lineTo(w * 0.22, h * 0.38)
      ..lineTo(w * 0.43, h * 0.77)
      ..lineTo(w * 0.66, h * 0.20)
      ..lineTo(w * 0.85, h * 0.69)
      ..lineTo(w, h * 0.42)
      ..lineTo(w, h)
      ..close();

    canvas.drawPath(
      mountains,
      Paint()
        ..color = const Color(0xFFC4E7D5)
            .withValues(alpha: 0.18),
    );

    final hills = Path()
      ..moveTo(0, h)
      ..lineTo(0, h * 0.92)
      ..quadraticBezierTo(
        w * 0.25,
        h * 0.65,
        w * 0.50,
        h * 0.88,
      )
      ..quadraticBezierTo(
        w * 0.80,
        h * 0.65,
        w,
        h * 0.78,
      )
      ..lineTo(w, h)
      ..close();

    canvas.drawPath(
      hills,
      Paint()
        ..color = Colors.white.withValues(
          alpha: 0.13,
        ),
    );
  }

  @override
  bool shouldRepaint(
      covariant _OutdoorLandscape oldDelegate,
      ) {
    return false;
  }
}