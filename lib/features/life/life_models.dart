// ==================================================
// MOBILEFITNESS LIFE
// MODELOS DE MASCOTAS Y GAMIFICACION
// ==================================================

String lifeDateKey(DateTime date) {
  return '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

// ==================================================
// MASCOTAS DISPONIBLES
// ==================================================

enum LifePet {
  bunny,
  cat,
  bear,
}

extension LifePetInfo on LifePet {
  String get defaultName => switch (this) {
    LifePet.bunny => 'Nova',
    LifePet.cat => 'Milo',
    LifePet.bear => 'Lumi',
  };

  String get label => switch (this) {
    LifePet.bunny => 'Conejito',
    LifePet.cat => 'Gatito',
    LifePet.bear => 'Osito',
  };
}

// ==================================================
// MISIONES DIARIAS
// ==================================================

enum LifeMission {
  water,
  activity,
  sleep,
  mood,
  nutrition,
  habit,
}

extension LifeMissionInfo on LifeMission {
  String get title => switch (this) {
    LifeMission.water =>
    'Registrar hidratación',
    LifeMission.activity =>
    'Registrar actividad física',
    LifeMission.sleep =>
    'Registrar descanso',
    LifeMission.mood =>
    'Registrar estado de ánimo',
    LifeMission.nutrition =>
    'Registrar alimentación',
    LifeMission.habit =>
    'Registrar un hábito',
  };

  int get xp => switch (this) {
    LifeMission.activity ||
    LifeMission.habit => 20,
    _ => 15,
  };

  int get coins => switch (this) {
    LifeMission.activity ||
    LifeMission.habit => 15,
    _ => 10,
  };

  Set<String> get logKinds => switch (this) {
    LifeMission.water => {'water'},
    LifeMission.activity => {'steps', 'workout'},
    LifeMission.sleep => {'sleep'},
    LifeMission.mood => {'mood'},
    LifeMission.nutrition => {'nutrition'},
    LifeMission.habit => {'habit'},
  };

  bool isEligible(Iterable<String> kinds) {
    return kinds.any(logKinds.contains);
  }

  String claimKey(DateTime date) {
    return '${lifeDateKey(date)}|$name';
  }
}

// ==================================================
// TIPOS DE OBJETOS
// ==================================================

enum LifeItemType {
  accessory,
  room,
}

// ==================================================
// TIENDA DE OBJETOS
// ==================================================

enum LifeItem {
  none,
  crown,
  bow,
  glasses,
  lavender,
  garden,
  stars,
}

extension LifeItemInfo on LifeItem {
  String get label => switch (this) {
    LifeItem.none => 'Sin accesorio',
    LifeItem.crown => 'Corona dorada',
    LifeItem.bow => 'Lazo rosa',
    LifeItem.glasses => 'Gafas elegantes',
    LifeItem.lavender => 'Habitación lavanda',
    LifeItem.garden => 'Jardín tranquilo',
    LifeItem.stars => 'Noche estrellada',
  };

  String get description => switch (this) {
    LifeItem.none =>
    'El aspecto natural de tu mascota.',
    LifeItem.crown =>
    'Una pequeña corona de color dorado.',
    LifeItem.bow =>
    'Un accesorio suave de color rosa.',
    LifeItem.glasses =>
    'Unas gafas para un nuevo estilo.',
    LifeItem.lavender =>
    'Tu habitación inicial.',
    LifeItem.garden =>
    'Un espacio natural de tonos verdes.',
    LifeItem.stars =>
    'Un refugio inspirado en la noche.',
  };

  LifeItemType get type => switch (this) {
    LifeItem.lavender ||
    LifeItem.garden ||
    LifeItem.stars => LifeItemType.room,
    _ => LifeItemType.accessory,
  };

  int get price => switch (this) {
    LifeItem.none ||
    LifeItem.lavender => 0,
    LifeItem.bow => 60,
    LifeItem.glasses => 90,
    LifeItem.crown => 120,
    LifeItem.garden => 180,
    LifeItem.stars => 220,
  };
}

// ==================================================
// ESTADO PERMANENTE DE MOBILEFITNESS LIFE
// ==================================================

class LifeState {
  final LifePet pet;
  final String petName;

  final int xp;
  final int coins;

  final Set<LifeItem> owned;
  final Set<String> claimed;

  final LifeItem accessory;
  final LifeItem room;

  LifeState({
    this.pet = LifePet.bunny,
    this.petName = 'Nova',
    this.xp = 0,
    this.coins = 0,
    Set<LifeItem> owned = const {},
    Set<String> claimed = const {},
    this.accessory = LifeItem.none,
    this.room = LifeItem.lavender,
  }) : owned = Set.unmodifiable(owned),
        claimed = Set.unmodifiable(claimed) {
    if (petName.trim().isEmpty ||
        petName.length > 24 ||
        xp < 0 ||
        coins < 0 ||
        accessory.type != LifeItemType.accessory ||
        room.type != LifeItemType.room ||
        !owns(accessory) ||
        !owns(room)) {
      throw ArgumentError(
        'El estado de la mascota no es válido.',
      );
    }
  }

  factory LifeState.initial() {
    return LifeState();
  }

  // ================================================
  // NIVELES
  // ================================================

  int get level => 1 + xp ~/ 100;

  int get currentLevelXp => xp % 100;

  int get remainingXp => 100 - currentLevelXp;

  double get levelProgress =>
      currentLevelXp / 100;

  String get levelTitle {
    if (level >= 50) return 'Maestro del bienestar';
    if (level >= 25) return 'Guardián del equilibrio';
    if (level >= 15) return 'Compañero experto';
    if (level >= 10) return 'Explorador avanzado';
    if (level >= 5) return 'Explorador';
    return 'Primeros pasos';
  }

  LifeState _copy({
    LifePet? pet,
    String? petName,
    int? xp,
    int? coins,
    Set<LifeItem>? owned,
    Set<String>? claimed,
    LifeItem? accessory,
    LifeItem? room,
  }) {
    return LifeState(
      pet: pet ?? this.pet,
      petName: petName ?? this.petName,
      xp: xp ?? this.xp,
      coins: coins ?? this.coins,
      owned: owned ?? this.owned,
      claimed: claimed ?? this.claimed,
      accessory: accessory ?? this.accessory,
      room: room ?? this.room,
    );
  }

  // ================================================
  // PERSONALIZAR LA MASCOTA
  // ================================================

  LifeState selectPet(LifePet selected) {
    if (selected == pet) return this;

    return _copy(
      pet: selected,
      petName: petName == pet.defaultName
          ? selected.defaultName
          : petName,
    );
  }

  LifeState rename(String name) {
    final value = name.trim();

    if (value.isEmpty || value.length > 24) {
      throw ArgumentError(
        'El nombre debe tener entre 1 y 24 caracteres.',
      );
    }

    return _copy(petName: value);
  }

  // ================================================
  // MISIONES RECLAMADAS
  // ================================================

  bool isClaimed(
      LifeMission mission,
      DateTime date,
      ) {
    return claimed.contains(
      mission.claimKey(date),
    );
  }

  int dailyCompleted(DateTime date) {
    return LifeMission.values.where(
          (mission) => isClaimed(mission, date),
    ).length;
  }

  LifeState claim(
      LifeMission mission,
      DateTime date, {
        required bool eligible,
      }) {
    if (!eligible) {
      throw StateError(
        'La misión todavía no está disponible.',
      );
    }

    final key = mission.claimKey(date);

    if (claimed.contains(key)) {
      return this;
    }

    return _copy(
      xp: xp + mission.xp,
      coins: coins + mission.coins,
      claimed: {
        ...claimed,
        key,
      },
    );
  }

  // ================================================
  // INVENTARIO Y TIENDA
  // ================================================

  bool owns(LifeItem item) {
    return item.price == 0 ||
        owned.contains(item);
  }

  bool isEquipped(LifeItem item) {
    return item.type == LifeItemType.accessory
        ? accessory == item
        : room == item;
  }

  bool canBuy(LifeItem item) {
    return !owns(item) &&
        coins >= item.price;
  }

  LifeState purchase(LifeItem item) {
    if (owns(item)) {
      return this;
    }

    if (coins < item.price) {
      throw StateError(
        'No tienes suficientes monedas.',
      );
    }

    return _copy(
      coins: coins - item.price,
      owned: {
        ...owned,
        item,
      },
    );
  }

  LifeState equip(LifeItem item) {
    if (!owns(item)) {
      throw StateError(
        'Este objeto todavía no está desbloqueado.',
      );
    }

    if (item.type == LifeItemType.accessory) {
      return _copy(accessory: item);
    }

    return _copy(room: item);
  }

  List<LifeItem> get inventory {
    return LifeItem.values.where(owns).toList();
  }

  // ================================================
  // SERIALIZACION
  // ================================================

  Map<String, dynamic> toMap() {
    return {
      'version': 1,
      'pet': pet.name,
      'petName': petName,
      'xp': xp,
      'coins': coins,
      'owned': [
        for (final item in owned)
          item.name,
      ],
      'claimed': claimed.toList(),
      'accessory': accessory.name,
      'room': room.name,
    };
  }

  factory LifeState.fromMap(
      Map<String, dynamic> map,
      ) {
    if (map['version'] != 1) {
      throw const FormatException(
        'Versión de MobileFitness Life desconocida.',
      );
    }

    return LifeState(
      pet: LifePet.values.byName(
        map['pet'] as String,
      ),
      petName: map['petName'] as String,
      xp: map['xp'] as int,
      coins: map['coins'] as int,
      owned: {
        for (final item in map['owned'] as List)
          LifeItem.values.byName(item as String),
      },
      claimed: Set<String>.from(
        map['claimed'] as List,
      ),
      accessory: LifeItem.values.byName(
        map['accessory'] as String,
      ),
      room: LifeItem.values.byName(
        map['room'] as String,
      ),
    );
  }
}