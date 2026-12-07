import 'dart:math' as math;

// ==================================================
// MOBILEFITNESS OUTDOOR
// MODELOS Y CALCULOS DE ACTIVIDAD
// ==================================================

enum OutdoorSport {
  walking,
  running,
  cycling,
}

extension OutdoorSportInfo on OutdoorSport {
  String get label => switch (this) {
    OutdoorSport.walking => 'Caminata',
    OutdoorSport.running => 'Carrera',
    OutdoorSport.cycling => 'Ciclismo',
  };

  // Limites tecnicos para descartar saltos del GPS.
  // No representan objetivos de entrenamiento.

  double get maxSpeed => switch (this) {
    OutdoorSport.walking => 7,
    OutdoorSport.running => 12,
    OutdoorSport.cycling => 25,
  };
}

// ==================================================
// FORMATO DE TIEMPO Y DISTANCIA
// ==================================================

String outdoorDuration(int seconds) {
  final safe = math.max(0, seconds);

  final hours = (safe ~/ 3600)
      .toString()
      .padLeft(2, '0');

  final minutes = ((safe ~/ 60) % 60)
      .toString()
      .padLeft(2, '0');

  final remaining = (safe % 60)
      .toString()
      .padLeft(2, '0');

  return '$hours:$minutes:$remaining';
}

String outdoorDateLabel(DateTime date) {
  final local = date.toLocal();

  return '${local.day.toString().padLeft(2, '0')}/'
      '${local.month.toString().padLeft(2, '0')}/'
      '${local.year}';
}

double outdoorAverageSpeed(
    double meters,
    int seconds,
    ) {
  if (seconds <= 0 || meters <= 0) {
    return 0;
  }

  return meters / seconds * 3.6;
}

String outdoorPace(
    double meters,
    int seconds,
    ) {
  if (meters <= 0 || seconds <= 0) {
    return '—';
  }

  final pace = (
      seconds / (meters / 1000)
  ).round();

  final minutes = pace ~/ 60;

  final remaining = (pace % 60)
      .toString()
      .padLeft(2, '0');

  return '$minutes:$remaining';
}

// ==================================================
// PUNTO GPS
// ==================================================

class OutdoorPoint {
  final double latitude;
  final double longitude;
  final double accuracy;
  final DateTime time;

  // Los segmentos permiten separar los recorridos
  // cuando el usuario pausa el seguimiento.

  final int segment;

  OutdoorPoint({
    required this.latitude,
    required this.longitude,
    required this.accuracy,
    required this.time,
    this.segment = 0,
  }) {
    if (!latitude.isFinite ||
        !longitude.isFinite ||
        !accuracy.isFinite ||
        latitude < -90 ||
        latitude > 90 ||
        longitude < -180 ||
        longitude > 180 ||
        accuracy < 0 ||
        segment < 0) {
      throw ArgumentError(
        'Coordenada GPS no válida.',
      );
    }
  }

  OutdoorPoint withSegment(int value) {
    return OutdoorPoint(
      latitude: latitude,
      longitude: longitude,
      accuracy: accuracy,
      time: time,
      segment: value,
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'lat': latitude,
      'lng': longitude,
      'accuracy': accuracy,
      'time': time.millisecondsSinceEpoch,
      'segment': segment,
    };
  }

  factory OutdoorPoint.fromMap(
      Map<String, dynamic> map,
      ) {
    return OutdoorPoint(
      latitude: (map['lat'] as num).toDouble(),
      longitude: (map['lng'] as num).toDouble(),
      accuracy:
      (map['accuracy'] as num).toDouble(),
      time: DateTime.fromMillisecondsSinceEpoch(
        map['time'] as int,
        isUtc: true,
      ),
      segment: map['segment'] as int,
    );
  }
}

// ==================================================
// DISTANCIA ENTRE COORDENADAS
// FORMULA DE HAVERSINE
// ==================================================

double outdoorDistanceBetween(
    OutdoorPoint first,
    OutdoorPoint second,
    ) {
  const earthRadius = 6371000.0;

  const radians = math.pi / 180;

  final lat1 = first.latitude * radians;
  final lat2 = second.latitude * radians;

  final deltaLat =
      (second.latitude - first.latitude) *
          radians;

  final deltaLon =
      (second.longitude - first.longitude) *
          radians;

  final sinLat = math.sin(deltaLat / 2);
  final sinLon = math.sin(deltaLon / 2);

  final a =
      sinLat * sinLat +
          math.cos(lat1) *
              math.cos(lat2) *
              sinLon *
              sinLon;

  final safe = a.clamp(0.0, 1.0).toDouble();

  final centralAngle = 2 *
      math.atan2(
        math.sqrt(safe),
        math.sqrt(1 - safe),
      );

  return earthRadius * centralAngle;
}

double outdoorRouteDistance(
    List<OutdoorPoint> points,
    ) {
  var meters = 0.0;

  for (var i = 1; i < points.length; i++) {
    final previous = points[i - 1];

    final current = points[i];

    // No unir dos segmentos separados por una pausa.

    if (previous.segment != current.segment) {
      continue;
    }

    meters += outdoorDistanceBetween(
      previous,
      current,
    );
  }

  return meters;
}

// ==================================================
// RESULTADOS DEL FILTRO GPS
// ==================================================

enum OutdoorPointResult {
  accepted,
  inaccurate,
  tooClose,
  invalidTime,
  unrealisticJump,
  limitReached,
}

// ==================================================
// CONTROLADOR DEL RECORRIDO
// ==================================================

class OutdoorTrace {
  static const maxPoints = 1200;

  final OutdoorSport sport;

  final List<OutdoorPoint> _points = [];

  int _segment = 0;

  double _meters = 0;

  OutdoorTrace({
    required this.sport,
  });

  List<OutdoorPoint> get points =>
      List<OutdoorPoint>.unmodifiable(_points);

  int get pointCount => _points.length;

  double get meters => _meters;

  bool get isFull =>
      _points.length >= maxPoints;

  // Al reanudar no se suma la distancia recorrida
  // mientras el seguimiento estuvo pausado.

  void breakSegment() {
    if (_points.isNotEmpty) {
      _segment = _points.last.segment + 1;
    }
  }

  OutdoorPointResult add(OutdoorPoint point) {
    if (isFull) {
      return OutdoorPointResult.limitReached;
    }

    if (point.accuracy <= 0 ||
        point.accuracy > 25) {
      return OutdoorPointResult.inaccurate;
    }

    if (_points.isEmpty) {
      _points.add(
        point.withSegment(_segment),
      );

      return OutdoorPointResult.accepted;
    }

    final previous = _points.last;

    final elapsed = point.time
        .difference(previous.time)
        .inMilliseconds /
        1000;

    if (elapsed <= 0) {
      return OutdoorPointResult.invalidTime;
    }

    // Primer punto despues de una pausa.

    if (previous.segment != _segment) {
      _points.add(
        point.withSegment(_segment),
      );

      return OutdoorPointResult.accepted;
    }

    // Si se pierde la señal durante un periodo
    // prolongado, iniciar un segmento separado.

    if (elapsed > 90) {
      breakSegment();

      _points.add(
        point.withSegment(_segment),
      );

      return OutdoorPointResult.accepted;
    }

    final distance = outdoorDistanceBetween(
      previous,
      point,
    );

    // Reducir movimientos falsos por ruido GPS.

    if (distance < 5) {
      return OutdoorPointResult.tooClose;
    }

    if (distance / elapsed > sport.maxSpeed) {
      return OutdoorPointResult.unrealisticJump;
    }

    _points.add(
      point.withSegment(_segment),
    );

    _meters += distance;

    return OutdoorPointResult.accepted;
  }
}

// ==================================================
// SESION DE ACTIVIDAD GUARDADA
// ==================================================

class OutdoorSession {
  final String id;

  final OutdoorSport sport;

  final DateTime startedAt;

  final int activeSeconds;

  final List<OutdoorPoint> points;

  OutdoorSession({
    required this.id,
    required this.sport,
    required this.startedAt,
    required this.activeSeconds,
    required List<OutdoorPoint> points,
  }) : points = List.unmodifiable(points) {
    if (id.trim().isEmpty ||
        activeSeconds < 1 ||
        this.points.isEmpty ||
        this.points.length >
            OutdoorTrace.maxPoints) {
      throw ArgumentError(
        'Actividad no válida.',
      );
    }

    for (var i = 1;
    i < this.points.length;
    i++) {
      final previous = this.points[i - 1];

      final current = this.points[i];

      if (!current.time.isAfter(previous.time) ||
          current.segment < previous.segment) {
        throw ArgumentError(
          'El orden del recorrido no es válido.',
        );
      }
    }
  }

  double get distanceMeters =>
      outdoorRouteDistance(points);

  double get distanceKm =>
      distanceMeters / 1000;

  double get averageSpeed =>
      outdoorAverageSpeed(
        distanceMeters,
        activeSeconds,
      );

  String get pace =>
      outdoorPace(
        distanceMeters,
        activeSeconds,
      );

  String get durationLabel =>
      outdoorDuration(activeSeconds);

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'sport': sport.name,
      'startedAt': startedAt
          .millisecondsSinceEpoch,
      'activeSeconds': activeSeconds,
      'points': [
        for (final point in points)
          point.toMap(),
      ],
    };
  }

  factory OutdoorSession.fromMap(
      Map<String, dynamic> map,
      ) {
    return OutdoorSession(
      id: map['id'] as String,

      sport: OutdoorSport.values.byName(
        map['sport'] as String,
      ),

      startedAt:
      DateTime.fromMillisecondsSinceEpoch(
        map['startedAt'] as int,
        isUtc: true,
      ),

      activeSeconds:
      map['activeSeconds'] as int,

      points: [
        for (final point
        in map['points'] as List)
          OutdoorPoint.fromMap(
            Map<String, dynamic>.from(
              point as Map,
            ),
          ),
      ],
    );
  }
}