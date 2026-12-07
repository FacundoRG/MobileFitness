import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'nutrition_legacy_models.dart';

class NutritionStorage {
  final String userId;

  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();

  NutritionStorage({required this.userId});

  factory NutritionStorage.forCurrentUser() {
    final user = FirebaseAuth.instance.currentUser;

    if (user == null) {
      throw StateError('Debes iniciar sesiÃ³n.');
    }

    return NutritionStorage(userId: user.uid);
  }

  String get _storageKey => 'mobilefitness_nutrition_v1_$userId';

  void _validateSession() {
    if (FirebaseAuth.instance.currentUser?.uid != userId) {
      throw StateError('La sesiÃ³n del usuario ha cambiado.');
    }
  }

  Future<NutritionData> load() async {
    _validateSession();

    final raw = await _preferences.getString(_storageKey);

    _validateSession();

    if (raw == null || raw.isEmpty) {
      return const NutritionData();
    }

    final decoded = jsonDecode(raw);

    if (decoded is! Map) {
      throw const FormatException('Formato nutricional incorrecto.');
    }

    return NutritionData.fromJson(Map<String, dynamic>.from(decoded));
  }

  Future<void> save(NutritionData data) async {
    _validateSession();

    final encoded = jsonEncode(data.toJson());

    await _preferences.setString(_storageKey, encoded);

    _validateSession();
  }

  Future<void> clear() async {
    _validateSession();

    await _preferences.remove(_storageKey);
  }
}

