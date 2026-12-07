import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:mobile_fitness/features/planner/planner_models.dart';

PlannerTask createTask({
  PlannerRepeat repeat = PlannerRepeat.once,
  String id = 'test_activity',
  String title = 'Caminata',
  int hour = 18,
}) {
  return PlannerTask(
    id: id,
    title: title,
    description: 'Actividad de prueba',
    category: PlannerCategory.activity,
    repeat: repeat,
    startDate: '2026-12-07',
    hour: hour,
    minute: 0,
    reminder: true,
  );
}

void main() {
  test('Actividad de una sola vez', () {
    final task = createTask();

    expect(task.occursOn(DateTime(2026, 12, 7)), isTrue);

    expect(task.occursOn(DateTime(2026, 12, 8)), isFalse);
  });

  test('Actividad recurrente diaria', () {
    final task = createTask(repeat: PlannerRepeat.daily);

    expect(task.occursOn(DateTime(2026, 12, 6)), isFalse);

    expect(task.occursOn(DateTime(2026, 12, 7)), isTrue);

    expect(task.occursOn(DateTime(2026, 12, 8)), isTrue);
  });

  test('Actividad recurrente semanal', () {
    final task = createTask(repeat: PlannerRepeat.weekly);

    expect(task.occursOn(DateTime(2026, 12, 7)), isTrue);

    expect(task.occursOn(DateTime(2026, 12, 14)), isTrue);

    expect(task.occursOn(DateTime(2026, 12, 15)), isFalse);
  });

  test('Cumplimiento independiente para cada fecha', () {
    final task = createTask(repeat: PlannerRepeat.daily);

    final monday = DateTime(2026, 12, 7);
    final tuesday = DateTime(2026, 12, 8);

    final updated = task.toggleCompletion(monday);

    expect(updated.isCompleted(monday), isTrue);

    expect(updated.isCompleted(tuesday), isFalse);

    final restored = updated.toggleCompletion(monday);

    expect(restored.isCompleted(monday), isFalse);
  });

  test('Orden cronológico y recuperación de JSON', () {
    final first = createTask(id: 'one', title: 'Desayuno', hour: 7);

    final second = createTask(id: 'two', title: 'Caminata', hour: 18);

    final date = DateTime(2026, 12, 7);

    final data = PlannerData(tasks: [second, first.toggleCompletion(date)]);

    final json = jsonEncode(data.toJson());

    final restored = PlannerData.fromJson(
      Map<String, dynamic>.from(jsonDecode(json) as Map),
    );

    expect(restored.tasksFor(date).first.title, 'Desayuno');

    expect(restored.tasksFor(date).last.title, 'Caminata');

    expect(restored.completedFor(date), 1);
  });
}
