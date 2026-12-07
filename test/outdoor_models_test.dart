import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:mobile_fitness/features/outdoor/outdoor_models.dart';

void main() {
  final start = DateTime.utc(
    2026, 12, 7, 12,
  );

  OutdoorPoint point(
      double longitude,
      int seconds, {
        double latitude = 0,
        double accuracy = 5,
        int segment = 0,
      }) {
    return OutdoorPoint(
      latitude: latitude,
      longitude: longitude,
      accuracy: accuracy,
      time: start.add(
        Duration(seconds: seconds),
      ),
      segment: segment,
    );
  }

  // PRUEBA 01

  test('Formatear correctamente la duración', () {
    expect(
      outdoorDuration(0),
      '00:00:00',
    );

    expect(
      outdoorDuration(65),
      '00:01:05',
    );

    expect(
      outdoorDuration(3661),
      '01:01:01',
    );
  });

  // PRUEBA 02

  test('Calcular distancia entre coordenadas', () {
    final first = point(0, 0);

    final second = point(0.001, 30);

    final distance =
    outdoorDistanceBetween(
      first,
      second,
    );

    expect(
      distance,
      closeTo(111.2, 0.5),
    );
  });

  // PRUEBA 03

  test('Calcular velocidad media', () {
    expect(
      outdoorAverageSpeed(
        1000,
        600,
      ),
      closeTo(6, 0.001),
    );

    expect(
      outdoorAverageSpeed(
        1000,
        0,
      ),
      0,
    );
  });

  // PRUEBA 04

  test('Calcular ritmo medio por kilómetro', () {
    expect(
      outdoorPace(
        1000,
        360,
      ),
      '6:00',
    );

    expect(
      outdoorPace(
        2000,
        750,
      ),
      '6:15',
    );

    expect(
      outdoorPace(
        0,
        100,
      ),
      '—',
    );
  });

  // PRUEBA 05

  test('Rechazar coordenadas inválidas', () {
    expect(
          () => point(
        200,
        0,
      ),
      throwsArgumentError,
    );

    expect(
          () => point(
        0,
        0,
        latitude: 100,
      ),
      throwsArgumentError,
    );

    expect(
          () => point(
        0,
        0,
        accuracy: -1,
      ),
      throwsArgumentError,
    );
  });

  // PRUEBA 06

  test('Descartar señales GPS imprecisas', () {
    final trace = OutdoorTrace(
      sport: OutdoorSport.walking,
    );

    final result = trace.add(
      point(
        0,
        0,
        accuracy: 80,
      ),
    );

    expect(
      result,
      OutdoorPointResult.inaccurate,
    );

    expect(
      trace.pointCount,
      0,
    );
  });

  // PRUEBA 07

  test('Descartar movimientos demasiado pequeños', () {
    final trace = OutdoorTrace(
      sport: OutdoorSport.walking,
    );

    trace.add(
      point(0, 0),
    );

    final result = trace.add(
      point(0.00001, 10),
    );

    expect(
      result,
      OutdoorPointResult.tooClose,
    );

    expect(trace.meters, 0);
  });

  // PRUEBA 08

  test('Descartar saltos GPS incompatibles', () {
    final trace = OutdoorTrace(
      sport: OutdoorSport.walking,
    );

    trace.add(
      point(0, 0),
    );

    final result = trace.add(
      point(0.1, 1),
    );

    expect(
      result,
      OutdoorPointResult.unrealisticJump,
    );

    expect(trace.pointCount, 1);
  });

  // PRUEBA 09

  test('Acumular un recorrido válido', () {
    final trace = OutdoorTrace(
      sport: OutdoorSport.walking,
    );

    trace.add(
      point(0, 0),
    );

    final result = trace.add(
      point(0.001, 30),
    );

    expect(
      result,
      OutdoorPointResult.accepted,
    );

    expect(
      trace.meters,
      closeTo(111.2, 0.5),
    );

    expect(trace.pointCount, 2);
  });

  // PRUEBA 10

  test('No sumar desplazamientos durante una pausa', () {
    final trace = OutdoorTrace(
      sport: OutdoorSport.walking,
    );

    trace.add(point(0, 0));
    trace.add(point(0.001, 30));

    trace.breakSegment();

    trace.add(point(0.1, 60));
    trace.add(point(0.101, 90));

    expect(trace.pointCount, 4);

    expect(
      trace.points[2].segment,
      1,
    );

    expect(
      trace.meters,
      closeTo(222.4, 1),
    );

    expect(
      outdoorRouteDistance(trace.points),
      closeTo(222.4, 1),
    );
  });

  // PRUEBA 11

  test('Separar recorridos cuando se pierde la señal', () {
    final trace = OutdoorTrace(
      sport: OutdoorSport.running,
    );

    trace.add(point(0, 0));

    trace.add(point(0.001, 30));

    trace.add(point(0.05, 150));

    expect(
      trace.points.last.segment,
      1,
    );

    expect(
      trace.meters,
      closeTo(111.2, 0.5),
    );
  });

  // PRUEBA 12

  test('Guardar y recuperar una actividad completa', () {
    final session = OutdoorSession(
      id: 'outdoor_test',
      sport: OutdoorSport.cycling,
      startedAt: start,
      activeSeconds: 60,
      points: [
        point(0, 0),
        point(0.001, 30),
        point(0.002, 60),
      ],
    );

    final encoded = jsonEncode(
      session.toMap(),
    );

    final restored =
    OutdoorSession.fromMap(
      Map<String, dynamic>.from(
        jsonDecode(encoded) as Map,
      ),
    );

    expect(
      restored.id,
      session.id,
    );

    expect(
      restored.sport,
      OutdoorSport.cycling,
    );

    expect(
      restored.activeSeconds,
      60,
    );

    expect(
      restored.points.length,
      3,
    );

    expect(
      restored.distanceMeters,
      closeTo(222.4, 1),
    );
  });
}