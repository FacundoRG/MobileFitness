import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

import 'planner_models.dart';

class PlannerStorage {
  final String userId;

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  PlannerStorage({required this.userId});

  factory PlannerStorage.forCurrentUser() {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw StateError('Debes iniciar sesión.');
    }

    return PlannerStorage(userId: user.uid);
  }

  String get _key => 'mobilefitness_planner_v1_$userId';

  void _validateSession() {
    if (FirebaseAuth.instance.currentUser?.uid != userId) {
      throw StateError('La sesión del usuario ha cambiado.');
    }
  }

  Future<PlannerData> load() async {
    _validateSession();

    final raw = await _storage.read(key: _key);

    _validateSession();

    if (raw == null || raw.isEmpty) {
      return const PlannerData();
    }

    final decoded = jsonDecode(raw);

    if (decoded is! Map) {
      throw const FormatException('No se pudo interpretar la agenda.');
    }

    return PlannerData.fromJson(Map<String, dynamic>.from(decoded));
  }

  Future<void> save(PlannerData data) async {
    _validateSession();

    if (data.tasks.length > 40) {
      throw StateError('Se alcanzó el límite de actividades.');
    }

    if (data.tasks.isEmpty) {
      await _storage.delete(key: _key);
    } else {
      await _storage.write(key: _key, value: jsonEncode(data.toJson()));
    }

    _validateSession();
  }

  Future<void> clear() async {
    _validateSession();

    await _storage.delete(key: _key);
  }
}
