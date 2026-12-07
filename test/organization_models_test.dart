import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:mobile_fitness/features/organization/organization_models.dart';

void main() {
  final monday = DateTime(2026, 12, 7);

  PersonalEvent createEvent({
    bool weekly = false,
    int minute = 480,
    String id = 'event_test',
  }) {
    return PersonalEvent(
      id: id,
      title: 'Actividad personal',
      date: monday,
      minuteOfDay: minute,
      category: EventCategory.personal,
      notes: 'Evento de prueba',
      weekly: weekly,
    );
  }

  RoutineExercise createExercise() {
    return RoutineExercise(
      name: 'Ejercicio de prueba',
      sets: 3,
      repetitions: 10,
      restSeconds: 60,
    );
  }

  PersonalRoutine createRoutine() {
    return PersonalRoutine(
      id: 'routine_test',
      name: 'Mi rutina',
      exercises: [
        createExercise(),
        createExercise(),
      ],
    );
  }

  // PRUEBA 01

  test('La semana comienza el lunes', () {
    expect(
      organizationWeekStart(
        DateTime(2026, 12, 9),
      ),
      monday,
    );
  });

  // PRUEBA 02

  test('Las semanas funcionan entre años', () {
    expect(
      organizationDateKey(
        organizationWeekStart(
          DateTime(2027, 1, 1),
        ),
      ),
      '2026-12-28',
    );
  });

  // PRUEBA 03

  test('Un evento normal solo aparece en su fecha', () {
    final event = createEvent();

    expect(
      event.occursOn(monday),
      isTrue,
    );

    expect(
      event.occursOn(
        organizationAddDays(monday, 7),
      ),
      isFalse,
    );
  });

  // PRUEBA 04

  test('Un evento semanal se repite correctamente', () {
    final event = createEvent(
      weekly: true,
    );

    expect(
      event.occursOn(
        organizationAddDays(monday, 7),
      ),
      isTrue,
    );

    expect(
      event.occursOn(
        organizationAddDays(monday, 14),
      ),
      isTrue,
    );

    expect(
      event.occursOn(
        organizationAddDays(monday, -7),
      ),
      isFalse,
    );

    expect(
      event.occursOn(
        organizationAddDays(monday, 1),
      ),
      isFalse,
    );
  });

  // PRUEBA 05

  test('Los eventos se ordenan por horario', () {
    final events = eventsForDate(
      [
        createEvent(
          id: 'second',
          minute: 720,
        ),
        createEvent(
          id: 'first',
          minute: 480,
        ),
      ],
      monday,
    );

    expect(
      events.first.id,
      'first',
    );

    expect(
      events.last.id,
      'second',
    );
  });

  // PRUEBA 06

  test('Se rechazan horarios inválidos', () {
    expect(
          () => createEvent(
        minute: 1440,
      ),
      throwsArgumentError,
    );

    expect(
          () => createEvent(
        minute: -1,
      ),
      throwsArgumentError,
    );
  });

  // PRUEBA 07

  test('Los eventos pueden guardarse y recuperarse', () {
    final original = createEvent(
      weekly: true,
    );

    final restored = PersonalEvent.fromMap(
      Map<String, dynamic>.from(
        jsonDecode(
          jsonEncode(original.toMap()),
        ) as Map,
      ),
    );

    expect(restored.id, original.id);
    expect(restored.title, original.title);
    expect(restored.date, original.date);
    expect(restored.weekly, isTrue);
    expect(restored.timeLabel, '08:00');
  });

  // PRUEBA 08

  test('Calcular las series y repeticiones', () {
    final routine = createRoutine();

    expect(
      routine.exercises.length,
      2,
    );

    expect(
      routine.totalSets,
      6,
    );

    expect(
      routine.totalRepetitions,
      60,
    );
  });

  // PRUEBA 09

  test('No se permiten rutinas sin ejercicios', () {
    expect(
          () => PersonalRoutine(
        id: 'empty',
        name: 'Rutina vacía',
        exercises: [],
      ),
      throwsArgumentError,
    );

    expect(
          () => RoutineExercise(
        name: 'Ejercicio incorrecto',
        sets: 0,
        repetitions: 10,
        restSeconds: 30,
      ),
      throwsArgumentError,
    );
  });

  // PRUEBA 10

  test('Guardar y recuperar una rutina completa', () {
    final original = createRoutine();

    final restored = PersonalRoutine.fromMap(
      Map<String, dynamic>.from(
        jsonDecode(
          jsonEncode(original.toMap()),
        ) as Map,
      ),
    );

    expect(restored.id, original.id);
    expect(restored.name, original.name);
    expect(restored.exercises.length, 2);
    expect(restored.totalSets, 6);
    expect(restored.totalRepetitions, 60);

    expect(
      restored.exercises.first.restSeconds,
      60,
    );
  });
}