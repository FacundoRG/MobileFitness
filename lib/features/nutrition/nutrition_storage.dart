import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'nutrition_models.dart';

// ==================================================
// ALMACENAMIENTO LOCAL DE NUTRITION PRO
// ==================================================

class NutritionStorage {
  final String uid;

  final FlutterSecureStorage _storage =
  const FlutterSecureStorage();

  NutritionStorage({
    required this.uid,
  }) {
    if (uid.trim().isEmpty) {
      throw ArgumentError(
        'Identificador de usuario incorrecto.',
      );
    }
  }

  static String keyFor(String uid) {
    return 'mf_nutrition_plan_v1_$uid';
  }

  String get _key => keyFor(uid);

  // ================================================
  // COMPROBAR SESION
  // ================================================

  void _checkSession() {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null ||
        user.uid != uid ||
        !user.emailVerified) {
      throw StateError(
        'La sesión del usuario no está disponible.',
      );
    }
  }

  // ================================================
  // CARGAR PLANIFICACION
  // ================================================

  Future<NutritionPlan> load() async {
    _checkSession();

    final raw = await _storage.read(
      key: _key,
    );

    _checkSession();

    if (raw == null) {
      return NutritionPlan.initial();
    }

    final decoded = jsonDecode(raw);

    if (decoded is! Map) {
      throw const FormatException(
        'No se pudo interpretar la planificación.',
      );
    }

    return NutritionPlan.fromMap(
      Map<String, dynamic>.from(decoded),
    );
  }

  // ================================================
  // GUARDAR PLANIFICACION
  // ================================================

  Future<void> save(
      NutritionPlan plan,
      ) async {
    _checkSession();

    final encoded = jsonEncode(
      plan.toMap(),
    );

    await _storage.write(
      key: _key,
      value: encoded,
    );

    _checkSession();
  }

  // ================================================
  // ELIMINACION DE DATOS
  // ================================================

  Future<void> delete() async {
    _checkSession();

    await _storage.delete(
      key: _key,
    );

    _checkSession();
  }
}