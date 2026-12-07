import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';

import 'package:mobile_fitness/features/life/life_models.dart';

void main() {
  final today = DateTime(2026, 12, 7);

  // PRUEBA 01

  test('La mascota comienza en el nivel uno', () {
    final state = LifeState.initial();

    expect(state.level, 1);
    expect(state.xp, 0);
    expect(state.coins, 0);
    expect(state.pet, LifePet.bunny);
    expect(state.petName, 'Nova');
  });

  // PRUEBA 02

  test('Reclamar una misión otorga recompensas', () {
    final state = LifeState.initial().claim(
      LifeMission.water,
      today,
      eligible: true,
    );

    expect(state.xp, 15);
    expect(state.coins, 10);

    expect(
      state.isClaimed(
        LifeMission.water,
        today,
      ),
      isTrue,
    );
  });

  // PRUEBA 03

  test('Una misión no puede duplicarse el mismo día', () {
    final state = LifeState.initial()
        .claim(
      LifeMission.water,
      today,
      eligible: true,
    )
        .claim(
      LifeMission.water,
      today,
      eligible: true,
    );

    expect(state.xp, 15);
    expect(state.coins, 10);
    expect(state.claimed.length, 1);
  });

  // PRUEBA 04

  test('Una misión puede reclamarse otro día', () {
    final tomorrow = DateTime(
      today.year,
      today.month,
      today.day + 1,
    );

    final state = LifeState.initial()
        .claim(
      LifeMission.water,
      today,
      eligible: true,
    )
        .claim(
      LifeMission.water,
      tomorrow,
      eligible: true,
    );

    expect(state.xp, 30);
    expect(state.coins, 20);
    expect(state.claimed.length, 2);
  });

  // PRUEBA 05

  test('No se permite reclamar misiones no disponibles', () {
    expect(
          () => LifeState.initial().claim(
        LifeMission.water,
        today,
        eligible: false,
      ),
      throwsStateError,
    );
  });

  // PRUEBA 06

  test('Actividad reconoce pasos y entrenamientos', () {
    expect(
      LifeMission.activity.isEligible(
        ['steps'],
      ),
      isTrue,
    );

    expect(
      LifeMission.activity.isEligible(
        ['workout'],
      ),
      isTrue,
    );

    expect(
      LifeMission.activity.isEligible(
        ['sleep'],
      ),
      isFalse,
    );
  });

  // PRUEBA 07

  test('Completar las seis misiones permite subir de nivel', () {
    var state = LifeState.initial();

    for (final mission
    in LifeMission.values) {
      state = state.claim(
        mission,
        today,
        eligible: true,
      );
    }

    expect(state.xp, 100);
    expect(state.coins, 70);
    expect(state.level, 2);
    expect(state.currentLevelXp, 0);
    expect(state.remainingXp, 100);

    expect(
      state.dailyCompleted(today),
      6,
    );
  });

  // PRUEBA 08

  test('No se permite comprar sin suficientes monedas', () {
    expect(
          () => LifeState.initial().purchase(
        LifeItem.crown,
      ),
      throwsStateError,
    );
  });

  // PRUEBA 09

  test('Comprar un objeto descuenta monedas una sola vez', () {
    final state = LifeState(
      coins: 200,
    )
        .purchase(LifeItem.crown)
        .purchase(LifeItem.crown);

    expect(state.coins, 80);

    expect(
      state.owns(LifeItem.crown),
      isTrue,
    );
  });

  // PRUEBA 10

  test('No se puede equipar un objeto bloqueado', () {
    expect(
          () => LifeState.initial().equip(
        LifeItem.glasses,
      ),
      throwsStateError,
    );
  });

  // PRUEBA 11

  test('Los accesorios y habitaciones son independientes', () {
    final state = LifeState(
      coins: 400,
    )
        .purchase(LifeItem.crown)
        .equip(LifeItem.crown)
        .purchase(LifeItem.garden)
        .equip(LifeItem.garden);

    expect(
      state.accessory,
      LifeItem.crown,
    );

    expect(
      state.room,
      LifeItem.garden,
    );

    expect(state.coins, 100);
  });

  // PRUEBA 12

  test('Cambiar de mascota conserva la experiencia', () {
    final state = LifeState(
      xp: 350,
      coins: 120,
    ).selectPet(LifePet.cat);

    expect(state.pet, LifePet.cat);
    expect(state.petName, 'Milo');
    expect(state.xp, 350);
    expect(state.level, 4);
    expect(state.coins, 120);

    final renamed = state.rename('Max');

    expect(renamed.petName, 'Max');
    expect(renamed.xp, 350);
  });

  // PRUEBA 13

  test('Guardar y recuperar el progreso completo', () {
    final original = LifeState(
      xp: 350,
      coins: 250,
    )
        .selectPet(LifePet.bear)
        .rename('Mi compañero')
        .purchase(LifeItem.crown)
        .equip(LifeItem.crown)
        .claim(
      LifeMission.water,
      today,
      eligible: true,
    );

    final restored = LifeState.fromMap(
      Map<String, dynamic>.from(
        jsonDecode(
          jsonEncode(original.toMap()),
        ) as Map,
      ),
    );

    expect(restored.pet, LifePet.bear);

    expect(
      restored.petName,
      'Mi compañero',
    );

    expect(restored.xp, 365);
    expect(restored.level, 4);
    expect(restored.coins, 140);

    expect(
      restored.accessory,
      LifeItem.crown,
    );

    expect(
      restored.isClaimed(
        LifeMission.water,
        today,
      ),
      isTrue,
    );
  });
}