import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'life_models.dart';

// ==================================================
// ALMACENAMIENTO PRIVADO DE MOBILEFITNESS LIFE
// ==================================================

class LifeStorage {
  final String uid;

  final FlutterSecureStorage _storage =
  const FlutterSecureStorage();

  LifeStorage({
    required this.uid,
  }) {
    if (uid.trim().isEmpty) {
      throw ArgumentError(
        'Identificador de usuario incorrecto.',
      );
    }
  }

  static String keyFor(String uid) {
    return 'mf_life_v1_$uid';
  }

  String get _key => keyFor(uid);

  // ================================================
  // VALIDAR SESION
  // ================================================

  void _checkSession() {
    final user =
        FirebaseAuth.instance.currentUser;

    if (user == null ||
        user.uid != uid ||
        !user.emailVerified) {
      throw StateError(
        'La sesión del usuario no está disponible.',
      );
    }
  }

  // ================================================
  // RECUPERAR PROGRESO
  // ================================================

  Future<LifeState> load() async {
    _checkSession();

    final raw = await _storage.read(
      key: _key,
    );

    _checkSession();

    if (raw == null) {
      return LifeState.initial();
    }

    final decoded = jsonDecode(raw);

    if (decoded is! Map) {
      throw const FormatException(
        'No se pudo recuperar el progreso.',
      );
    }

    return LifeState.fromMap(
      Map<String, dynamic>.from(decoded),
    );
  }

  // ================================================
  // GUARDAR PROGRESO
  // ================================================

  Future<void> save(LifeState state) async {
    _checkSession();

    await _storage.write(
      key: _key,
      value: jsonEncode(
        state.toMap(),
      ),
    );

    _checkSession();
  }

  // ================================================
  // ELIMINAR INFORMACION LOCAL
  // ================================================

  Future<void> delete() async {
    _checkSession();

    await _storage.delete(
      key: _key,
    );

    _checkSession();
  }
}