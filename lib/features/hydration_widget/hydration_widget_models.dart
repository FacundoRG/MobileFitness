import 'dart:convert';

// ==================================================
// MOBILEFITNESS HYDRATION WIDGET
// MODELOS Y CALCULOS
// ==================================================

String hydrationWidgetDay(DateTime date) {
  return '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

// ==================================================
// VALIDAR META DE HIDRATACION
// ==================================================

int? hydrationWidgetGoal(Object? value) {
  if (value is! num ||
      !value.isFinite ||
      value <= 0 ||
      value > 1000000 ||
      value != value.round()) {
    return null;
  }

  return value.toInt();
}

// ==================================================
// SUMAR REGISTROS DE AGUA
// ==================================================

int hydrationWidgetTotal(
    Iterable<Map<String, dynamic>> records,
    String day,
    ) {
  var total = 0.0;

  for (final record in records) {
    if (record['kind'] != 'water' ||
        record['day'] != day) {
      continue;
    }

    final value = record['value'];

    if (value is! num ||
        !value.isFinite ||
        value <= 0 ||
        value > 5000) {
      continue;
    }

    total += value;
  }

  return total.round();
}

// ==================================================
// RESUMEN DEL WIDGET
// ==================================================

class HydrationWidgetData {
  final String day;

  final int totalMl;

  final int? goalMl;

  final DateTime updatedAt;

  HydrationWidgetData({
    required this.day,
    required this.totalMl,
    required this.goalMl,
    required this.updatedAt,
  }) {
    final parsed = DateTime.tryParse(day);

    if (parsed == null ||
        hydrationWidgetDay(parsed) != day ||
        totalMl < 0 ||
        (goalMl != null &&
            hydrationWidgetGoal(goalMl) == null)) {
      throw ArgumentError(
        'Resumen de hidratación incorrecto.',
      );
    }
  }

  int? get percentage {
    final goal = goalMl;

    if (goal == null) return null;

    return (totalMl / goal * 100).round();
  }

  double get progress {
    final goal = goalMl;

    if (goal == null) return 0;

    return (totalMl / goal)
        .clamp(0.0, 1.0)
        .toDouble();
  }

  // ================================================
  // COMPROBAR VIGENCIA
  // ================================================

  bool isFresh(DateTime now) {
    if (day != hydrationWidgetDay(now)) {
      return false;
    }

    final age = now.difference(updatedAt);

    return !age.isNegative &&
        age <= const Duration(hours: 2);
  }

  // ================================================
  // INFORMACION COMPARTIDA CON ANDROID
  // ================================================

  Map<String, dynamic> toMap() {
    return {
      'version': 1,
      'day': day,
      'totalMl': totalMl,
      'goalMl': goalMl,
      'updatedAt': updatedAt.millisecondsSinceEpoch,
    };
  }

  String encode() => jsonEncode(toMap());

  factory HydrationWidgetData.fromMap(
      Map<String, dynamic> map,
      ) {
    if (map['version'] != 1) {
      throw const FormatException(
        'Versión de widget desconocida.',
      );
    }

    return HydrationWidgetData(
      day: map['day'] as String,
      totalMl: map['totalMl'] as int,
      goalMl: map['goalMl'] as int?,
      updatedAt: DateTime.fromMillisecondsSinceEpoch(
        map['updatedAt'] as int,
      ),
    );
  }
}