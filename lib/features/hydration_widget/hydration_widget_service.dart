import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:home_widget/home_widget.dart';

import 'hydration_widget_models.dart';

// ==================================================
// MOBILEFITNESS HYDRATION WIDGET
// SERVICIO DE SINCRONIZACION
// ==================================================

class HydrationWidgetService
    with WidgetsBindingObserver {
  HydrationWidgetService._();

  static final instance =
  HydrationWidgetService._();

  static const providerName =
      'com.mobilefitness.mobile_fitness.'
      'HydrationWidgetProvider';

  static const payloadKey =
      'mf_hydration_widget_payload_v1';

  final _storage =
  const FlutterSecureStorage();

  StreamSubscription<String?>? _authSubscription;

  StreamSubscription<
      QuerySnapshot<Map<String, dynamic>>>?
  _logsSubscription;

  StreamSubscription<
      DocumentSnapshot<Map<String, dynamic>>>?
  _goalSubscription;

  Timer? _timer;

  Future<void> _tail = Future<void>.value();

  bool _running = false;

  int _generation = 0;

  String? _day;

  int? _total;

  int? _goal;

  DateTime? _confirmedAt;

  // ================================================
  // PLATAFORMA Y SESION
  // ================================================

  bool get supported =>
      !kIsWeb &&
          defaultTargetPlatform == TargetPlatform.android;

  String? get _activeUid {
    if (Firebase.apps.isEmpty) {
      return null;
    }

    final user =
        FirebaseAuth.instance.currentUser;

    return user?.emailVerified == true
        ? user?.uid
        : null;
  }

  static String consentKey(String uid) {
    return 'mf_hydration_widget_consent_v1_$uid';
  }

  bool _valid(int generation, String uid) {
    return _running &&
        generation == _generation &&
        uid == _activeUid;
  }

  // ================================================
  // SERIALIZAR OPERACIONES
  // ================================================

  Future<void> _queue(
      Future<void> Function() action,
      ) {
    final next = _tail.then(
          (_) => action(),
    );

    _tail = next.then<void>(
          (_) {},
      onError: (Object error, StackTrace stack) {},
    );

    return next;
  }

  void _safe(Future<void> future) {
    unawaited(
      future.catchError(
            (Object error, StackTrace stack) {
          debugPrint(
            'MobileFitness: no se pudo '
                'actualizar el widget.',
          );
        },
      ),
    );
  }

  // ================================================
  // PREFERENCIAS PRIVADAS
  // ================================================

  Future<bool> isEnabled(String uid) async {
    if (_activeUid != uid) {
      throw StateError('Sesión no disponible.');
    }

    final value = await _storage.read(
      key: consentKey(uid),
    );

    if (_activeUid != uid) {
      throw StateError('La sesión ha cambiado.');
    }

    return value == 'true';
  }

  Future<void> setEnabled({
    required String uid,
    required bool enabled,
  }) async {
    if (!supported ||
        _activeUid != uid) {
      throw StateError(
        'Sesión o plataforma no disponible.',
      );
    }

    if (enabled) {
      await _storage.write(
        key: consentKey(uid),
        value: 'true',
      );
    } else {
      await _storage.delete(
        key: consentKey(uid),
      );
    }

    await refresh();

    if (_activeUid != uid) {
      throw StateError('La sesión ha cambiado.');
    }
  }

  // ================================================
  // ACTUALIZAR WIDGET NATIVO
  // ================================================

  Future<void> _writePayload(
      String? payload,
      ) async {
    final saved =
    await HomeWidget.saveWidgetData<String>(
      payloadKey,
      payload,
    );

    if (saved == false) {
      throw StateError(
        'No se pudo guardar el resumen.',
      );
    }

    final updated = await HomeWidget.updateWidget(
      qualifiedAndroidName: providerName,
    );

    if (updated == false) {
      throw StateError(
        'No se pudo solicitar la actualización.',
      );
    }
  }

  Future<void> _hide() {
    return _writePayload(null);
  }

  Future<void> _publish(
      int generation,
      String uid,
      ) async {
    if (!_valid(generation, uid)) return;

    final day = _day;
    final total = _total;
    final confirmedAt = _confirmedAt;

    if (day == null ||
        total == null ||
        confirmedAt == null) {
      await _hide();
      return;
    }

    final data = HydrationWidgetData(
      day: day,
      totalMl: total,
      goalMl: _goal,
      updatedAt: confirmedAt,
    );

    if (!data.isFresh(DateTime.now())) {
      await _hide();
      return;
    }

    if (!_valid(generation, uid)) return;

    await _writePayload(data.encode());
  }

  // ================================================
  // CANCELAR CONSULTAS ANTERIORES
  // ================================================

  Future<void> _cancelSources() async {
    final logs = _logsSubscription;
    final goal = _goalSubscription;

    _logsSubscription = null;
    _goalSubscription = null;

    await logs?.cancel();
    await goal?.cancel();
  }

  // ================================================
  // ACTUALIZAR SESION Y CONSULTAS
  // ================================================

  Future<void> refresh() {
    if (!supported || !_running) {
      return Future<void>.value();
    }

    final generation = ++_generation;

    return _queue(() async {
      if (generation != _generation ||
          !_running) {
        return;
      }

      await _cancelSources();

      _total = null;
      _goal = null;
      _confirmedAt = null;

      _day = hydrationWidgetDay(DateTime.now());

      // Eliminar primero los datos anteriores.
      await _hide();

      final uid = _activeUid;

      if (uid == null ||
          !_valid(generation, uid)) {
        return;
      }

      final enabled = await isEnabled(uid);

      if (!enabled ||
          !_valid(generation, uid)) {
        return;
      }

      final day = _day!;

      final userRef = FirebaseFirestore.instance
          .collection('users')
          .doc(uid);

      // ============================================
      // CONSULTAR META PERSONAL
      // ============================================

      _goalSubscription = userRef
          .collection('assessment')
          .doc('initial')
          .snapshots(
        includeMetadataChanges: true,
      )
          .listen(
            (snapshot) {
          if (!_valid(generation, uid)) return;

          if (snapshot.metadata.isFromCache ||
              snapshot.metadata.hasPendingWrites) {
            return;
          }

          _safe(
            _queue(() async {
              if (!_valid(generation, uid)) return;

              _goal = hydrationWidgetGoal(
                snapshot.data()?['waterTarget'],
              );

              await _publish(generation, uid);
            }),
          );
        },

        onError: (Object error, StackTrace stack) {
          _safe(
            _queue(() async {
              if (!_valid(generation, uid)) return;

              _goal = null;

              await _publish(generation, uid);
            }),
          );
        },
      );

      // ============================================
      // CONSULTAR AGUA DEL DIA
      // ============================================

      _logsSubscription = userRef
          .collection('logs')
          .where('day', isEqualTo: day)
          .snapshots(
        includeMetadataChanges: true,
      )
          .listen(
            (snapshot) {
          if (!_valid(generation, uid)) return;

          // No presentar escrituras pendientes
          // como registros confirmados.
          if (snapshot.metadata.isFromCache ||
              snapshot.metadata.hasPendingWrites) {
            return;
          }

          final total = hydrationWidgetTotal(
            snapshot.docs.map(
                  (document) => document.data(),
            ),
            day,
          );

          final confirmedAt = DateTime.now();

          _safe(
            _queue(() async {
              if (!_valid(generation, uid)) return;

              _total = total;
              _confirmedAt = confirmedAt;

              await _publish(generation, uid);
            }),
          );
        },

        onError: (Object error, StackTrace stack) {
          _safe(
            _queue(() async {
              if (!_valid(generation, uid)) return;

              _total = null;
              _confirmedAt = null;

              await _hide();
            }),
          );
        },
      );
    });
  }

  // ================================================
  // INICIALIZACION
  // ================================================

  void start() {
    if (!supported ||
        _running ||
        Firebase.apps.isEmpty) {
      return;
    }

    _running = true;

    WidgetsBinding.instance.addObserver(this);

    _authSubscription =
        FirebaseAuth.instance.userChanges()
            .map(
              (user) => user?.emailVerified == true
              ? user?.uid
              : null,
        )
            .distinct()
            .listen((_) {
          _safe(refresh());
        });

    _timer = Timer.periodic(
      const Duration(minutes: 1),
          (_) {
        final currentDay =
        hydrationWidgetDay(DateTime.now());

        if (_day != currentDay) {
          _safe(refresh());
          return;
        }

        final confirmedAt = _confirmedAt;

        if (confirmedAt != null &&
            DateTime.now().difference(confirmedAt) >
                const Duration(hours: 2)) {
          _safe(refresh());
        }
      },
    );
  }

  // ================================================
  // ACTUALIZACION AL REGRESAR A LA APP
  // ================================================

  @override
  void didChangeAppLifecycleState(
      AppLifecycleState state,
      ) {
    if (_running &&
        state == AppLifecycleState.resumed) {
      _safe(refresh());
    }
  }

  // ================================================
  // SOLICITAR INSTALACION DEL WIDGET
  // ================================================

  Future<void> requestPin() async {
    if (!supported) {
      throw UnsupportedError(
        'Esta versión requiere Android.',
      );
    }

    await HomeWidget.requestPinWidget(
      qualifiedAndroidName: providerName,
    );
  }

  // ================================================
  // ELIMINACION DE DATOS LOCALES
  // ================================================

  Future<void> clearForUser(String uid) async {
    if (_activeUid != uid) {
      throw StateError(
        'La sesión no está disponible.',
      );
    }

    await _storage.delete(
      key: consentKey(uid),
    );

    await refresh();
  }

  // ================================================
  // FINALIZAR SERVICIO
  // ================================================

  void stop() {
    if (!_running) return;

    _running = false;

    _generation++;

    WidgetsBinding.instance.removeObserver(this);

    _timer?.cancel();
    _timer = null;

    final subscription = _authSubscription;

    _authSubscription = null;

    unawaited(subscription?.cancel());

    _safe(
      _queue(_cancelSources),
    );
  }
}