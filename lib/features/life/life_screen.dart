import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/services/app_preferences.dart';
import '../../core/services/firestore_service.dart';

import '../../shared/models/wellness_log.dart';

import 'life_models.dart';
import 'life_storage.dart';
import 'pet_artwork.dart';

// ==================================================
// MOBILEFITNESS LIFE
// ==================================================

class LifeScreen extends StatefulWidget {
  final WidgetBuilder? legacyBuilder;

  const LifeScreen({
    super.key,
    this.legacyBuilder,
  });

  @override
  State<LifeScreen> createState() =>
      _LifeScreenState();
}

class _LifeScreenState extends State<LifeScreen> {
  final _auth = FirebaseAuth.instance;
  final _service = FirestoreService();

  late final String? _uid;

  LifeStorage? _storage;

  LifeState _life = LifeState.initial();

  StreamSubscription<User?>? _subscription;

  Timer? _dateTimer;

  late Stream<List<WellnessLog>> _logs;

  String _today = lifeDateKey(
    DateTime.now(),
  );

  bool _loading = true;
  bool _saving = false;
  bool _failed = false;
  bool _invalidSession = false;
  bool _inventoryOnly = false;

  bool get _authorized =>
      !_invalidSession &&
          _uid != null &&
          _auth.currentUser?.uid == _uid &&
          _auth.currentUser?.emailVerified == true;

  bool get _dark =>
      Theme.of(context).brightness ==
          Brightness.dark;

  Color get _accent => _dark
      ? const Color(0xFFC4B1FF)
      : const Color(0xFF7955D9);

  Color get _foreground =>
      Theme.of(context).colorScheme.onSurface;

  Color get _muted =>
      Theme.of(context).colorScheme.onSurfaceVariant;

  Color get _surface =>
      Theme.of(context).colorScheme.surface;

  bool get _reduced =>
      MediaQuery.of(context).disableAnimations ||
          AppPreferences.instance.reduceMotion;

  // ================================================
  // INICIALIZACION
  // ================================================

  @override
  void initState() {
    super.initState();

    _uid = _auth.currentUser?.uid;

    final uid = _uid;

    if (uid != null) {
      _storage = LifeStorage(
        uid: uid,
      );
    }

    _logs = _authorized
        ? _service.watchLogs()
        : Stream.value(
      const <WellnessLog>[],
    );

    _subscription = _auth.userChanges().listen(
          (user) {
        if (!mounted) return;

        if (user?.uid != _uid ||
            user?.emailVerified != true) {
          setState(() {
            _invalidSession = true;
            _life = LifeState.initial();
          });
        }
      },
    );

    // Actualizar el día sin reiniciar la pantalla.

    _dateTimer = Timer.periodic(
      const Duration(minutes: 1),
          (_) {
        if (!mounted) return;

        final today = lifeDateKey(
          DateTime.now(),
        );

        if (today != _today) {
          setState(() {
            _today = today;
          });
        }
      },
    );

    unawaited(_load());
  }

  Future<void> _load() async {
    final storage = _storage;

    if (!_authorized || storage == null) {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }

      return;
    }

    setState(() {
      _loading = true;
      _failed = false;
    });

    try {
      final state = await storage.load();

      if (!mounted || !_authorized) {
        return;
      }

      setState(() {
        _life = state;
      });
    } catch (_) {
      if (mounted && _authorized) {
        setState(() {
          _failed = true;
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
        });
      }
    }
  }

  void _message(String message) {
    if (!mounted || !_authorized) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  Future<bool> _save(LifeState state) async {
    final storage = _storage;

    if (!_authorized ||
        _loading ||
        _saving ||
        _failed ||
        storage == null) {
      return false;
    }

    setState(() {
      _saving = true;
    });

    try {
      await storage.save(state);

      if (!mounted || !_authorized) {
        return false;
      }

      setState(() {
        _life = state;
      });

      return true;
    } catch (_) {
      _message(
        'No se pudieron guardar los cambios.',
      );

      return false;
    } finally {
      if (mounted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  // ================================================
  // CAMBIAR NOMBRE
  // ================================================

  Future<void> _rename() async {
    if (_saving || !_authorized) return;

    final result = await showDialog<String>(
      context: context,
      builder: (_) => _PetNameDialog(
        initialName: _life.petName,
      ),
    );

    if (!mounted ||
        !_authorized ||
        result == null) {
      return;
    }

    try {
      final saved = await _save(
        _life.rename(result),
      );

      if (saved) {
        _message(
          'Nombre de mascota actualizado.',
        );
      }
    } catch (_) {
      _message('El nombre no es válido.');
    }
  }

  // ================================================
  // CAMBIAR MASCOTA
  // ================================================

  Future<void> _selectPet(
      LifePet pet,
      ) async {
    if (_saving ||
        !_authorized ||
        pet == _life.pet) {
      return;
    }

    final saved = await _save(
      _life.selectPet(pet),
    );

    if (saved) {
      _message(
        'Has seleccionado a ${_life.petName}.',
      );
    }
  }

  // ================================================
  // REGISTROS DISPONIBLES DEL DIA
  // ================================================

  Set<String> _kindsForDate(
      List<WellnessLog> logs,
      DateTime date,
      ) {
    final day = lifeDateKey(date);

    return logs
        .where(
          (log) =>
      log.day == day &&
          log.value > 0,
    )
        .map(
          (log) => log.kind.name,
    )
        .toSet();
  }

  // ================================================
  // RECLAMAR EXPERIENCIA Y MONEDAS
  // ================================================

  Future<void> _claim(
      LifeMission mission,
      List<WellnessLog> logs,
      ) async {
    if (_saving || !_authorized) return;

    final now = DateTime.now();

    final kinds = _kindsForDate(
      logs,
      now,
    );

    if (_life.isClaimed(mission, now)) {
      _message(
        'Ya reclamaste esta misión hoy.',
      );

      return;
    }

    if (!mission.isEligible(kinds)) {
      _message(
        'Todavía no hay un registro disponible '
            'para esta misión.',
      );

      return;
    }

    final previousLevel = _life.level;

    final updated = _life.claim(
      mission,
      now,
      eligible: true,
    );

    final saved = await _save(updated);

    if (!saved || !mounted) return;

    if (_life.level > previousLevel) {
      await _showLevelUp();
    } else {
      _message(
        '+${mission.xp} XP · '
            '+${mission.coins} monedas',
      );
    }
  }

  // ================================================
  // SUBIDA DE NIVEL
  // ================================================

  Future<void> _showLevelUp() async {
    if (!_authorized) return;

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TweenAnimationBuilder<double>(
                tween: Tween<double>(
                  begin: 0.8,
                  end: 1,
                ),
                duration: _reduced
                    ? Duration.zero
                    : const Duration(
                  milliseconds: 500,
                ),
                curve: Curves.easeOutBack,
                builder: (context, value, child) {
                  return Transform.scale(
                    scale: value,
                    child: child,
                  );
                },
                child: Container(
                  width: 95,
                  height: 95,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE7B74E)
                        .withValues(alpha: 0.15),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.emoji_events_rounded,
                    color: Color(0xFFD6A63E),
                    size: 61,
                  ),
                ),
              ),
              const SizedBox(height: 22),
              Text(
                '¡Nuevo nivel!',
                textAlign: TextAlign.center,
                style: Theme.of(dialogContext)
                    .textTheme
                    .headlineSmall,
              ),
              const SizedBox(height: 10),
              Text(
                'Nivel ${_life.level}',
                style: TextStyle(
                  color: _accent,
                  fontSize: 29,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _life.levelTitle,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 15),
              const Text(
                'Disfruta tu progreso a tu ritmo.',
                textAlign: TextAlign.center,
              ),
            ],
          ),
          actions: [
            FilledButton(
              onPressed: () =>
                  Navigator.pop(dialogContext),
              child: const Text('Continuar'),
            ),
          ],
        );
      },
    );
  }

  // ================================================
  // COMPRAR Y EQUIPAR OBJETOS
  // ================================================

  Future<void> _useItem(
      LifeItem item,
      ) async {
    if (_saving || !_authorized) return;

    if (_life.isEquipped(item)) return;

    if (_life.owns(item)) {
      final saved = await _save(
        _life.equip(item),
      );

      if (saved) {
        _message(
          '${item.label} equipado.',
        );
      }

      return;
    }

    if (!_life.canBuy(item)) {
      _message(
        'No tienes suficientes monedas.',
      );

      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          title: const Text(
            'Desbloquear objeto',
          ),
          content: Text(
            '¿Quieres desbloquear '
                '${item.label} por '
                '${item.price} monedas virtuales?',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(
                dialogContext,
                false,
              ),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(
                dialogContext,
                true,
              ),
              child: const Text('Desbloquear'),
            ),
          ],
        );
      },
    );

    if (!mounted ||
        !_authorized ||
        confirmed != true ||
        _saving) {
      return;
    }

    try {
      final updated = _life
          .purchase(item)
          .equip(item);

      final saved = await _save(updated);

      if (saved) {
        _message(
          '${item.label} desbloqueado.',
        );
      }
    } catch (_) {
      _message(
        'No se pudo desbloquear este objeto.',
      );
    }
  }

  // ================================================
  // SISTEMA ANTERIOR DE RECOMPENSAS
  // ================================================

  Future<void> _openLegacy() async {
    final builder = widget.legacyBuilder;

    if (!_authorized ||
        _saving ||
        builder == null) {
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: builder,
      ),
    );
  }

  // ================================================
  // ICONOS
  // ================================================

  IconData _missionIcon(
      LifeMission mission,
      ) {
    return switch (mission) {
      LifeMission.water =>
      Icons.water_drop_rounded,
      LifeMission.activity =>
      Icons.directions_walk_rounded,
      LifeMission.sleep =>
      Icons.bedtime_rounded,
      LifeMission.mood =>
      Icons.favorite_border_rounded,
      LifeMission.nutrition =>
      Icons.restaurant_rounded,
      LifeMission.habit =>
      Icons.task_alt_rounded,
    };
  }

  Color _missionColor(
      LifeMission mission,
      ) {
    return switch (mission) {
      LifeMission.water =>
      const Color(0xFF3998CF),
      LifeMission.activity =>
      const Color(0xFFD0914B),
      LifeMission.sleep =>
      const Color(0xFF8272C8),
      LifeMission.mood =>
      const Color(0xFFD47BA2),
      LifeMission.nutrition =>
      const Color(0xFF328A68),
      LifeMission.habit =>
      const Color(0xFF39978C),
    };
  }

  IconData _itemIcon(LifeItem item) {
    return switch (item) {
      LifeItem.none =>
      Icons.pets_rounded,
      LifeItem.crown =>
      Icons.emoji_events_rounded,
      LifeItem.bow =>
      Icons.favorite_rounded,
      LifeItem.glasses =>
      Icons.remove_red_eye_outlined,
      LifeItem.lavender =>
      Icons.home_rounded,
      LifeItem.garden =>
      Icons.local_florist_rounded,
      LifeItem.stars =>
      Icons.nights_stay_rounded,
    };
  }

  Color _itemColor(LifeItem item) {
    return switch (item) {
      LifeItem.crown =>
      const Color(0xFFD5A740),
      LifeItem.bow =>
      const Color(0xFFD47BA2),
      LifeItem.glasses =>
      const Color(0xFF6572AB),
      LifeItem.garden =>
      const Color(0xFF328A68),
      LifeItem.stars =>
      const Color(0xFF6F79C2),
      _ => _accent,
    };
  }

  // ================================================
  // CONTADOR DE MONEDAS
  // ================================================

  Widget _coinCounter() {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 13,
        vertical: 9,
      ),
      decoration: BoxDecoration(
        color: const Color(0xFFE8B848)
            .withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.monetization_on_rounded,
            color: Color(0xFFD1A13A),
            size: 21,
          ),
          const SizedBox(width: 6),
          Text(
            '${_life.coins}',
            style: TextStyle(
              color: _foreground,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }

  // ================================================
  // TITULOS
  // ================================================

  Widget _section(
      String title, {
        String? subtitle,
      }) {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: _foreground,
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 6),
          Text(
            subtitle,
            style: TextStyle(
              color: _muted,
              fontSize: 12,
              height: 1.4,
            ),
          ),
        ],
      ],
    );
  }

  // ================================================
  // NIVEL DE MASCOTA
  // ================================================

  Widget _levelCard() {
    return Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(23),
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 55,
                height: 55,
                decoration: BoxDecoration(
                  color: _accent.withValues(
                    alpha: 0.12,
                  ),
                  borderRadius:
                  BorderRadius.circular(18),
                ),
                child: Icon(
                  Icons.auto_awesome_rounded,
                  color: _accent,
                  size: 29,
                ),
              ),
              const SizedBox(width: 13),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Nivel ${_life.level}',
                      style: TextStyle(
                        color: _foreground,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _life.levelTitle,
                      style: TextStyle(
                        color: _muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              _coinCounter(),
            ],
          ),
          const SizedBox(height: 18),
          TweenAnimationBuilder<double>(
            tween: Tween<double>(
              begin: 0,
              end: _life.levelProgress,
            ),
            duration: _reduced
                ? Duration.zero
                : const Duration(
              milliseconds: 500,
            ),
            builder: (context, value, child) {
              return ClipRRect(
                borderRadius:
                BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  minHeight: 8,
                  value: value,
                  color: _accent,
                  backgroundColor:
                  _accent.withValues(
                    alpha: 0.10,
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 10),
          Text(
            '${_life.currentLevelXp}/100 XP '
                '· Faltan ${_life.remainingXp} XP',
            style: TextStyle(
              color: _accent,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${_life.xp} XP acumulados',
            style: TextStyle(
              color: _muted,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }

  // ================================================
  // PESTANA MASCOTA
  // ================================================

  Widget _petTab() {
    final now = DateTime.now();

    final completed =
    _life.dailyCompleted(now);

    return ListView(
      key: const PageStorageKey('life_pet'),
      padding: const EdgeInsets.all(16),
      children: [
        _section(
          'Mi mundo virtual',
          subtitle:
          'Tu compañero en cada pequeño avance.',
        ),

        const SizedBox(height: 17),

        LifePetArtwork(
          life: _life,
          reduceMotion: _reduced,
        ),

        const SizedBox(height: 13),

        Text(
          'Pulsa sobre tu mascota para saludarla.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _muted,
            fontSize: 11,
          ),
        ),

        const SizedBox(height: 14),

        Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Text(
                    _life.petName,
                    style: TextStyle(
                      color: _foreground,
                      fontSize: 28,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_life.pet.label} '
                        '· Compañero de bienestar',
                    style: TextStyle(
                      color: _muted,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: 'Cambiar nombre',
              onPressed: _rename,
              icon: Icon(
                Icons.edit_outlined,
                color: _accent,
              ),
            ),
          ],
        ),

        const SizedBox(height: 18),

        _levelCard(),

        const SizedBox(height: 23),

        _section('Elige tu compañero'),

        const SizedBox(height: 12),

        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final pet in LifePet.values)
              ChoiceChip(
                avatar: const Icon(
                  Icons.pets_rounded,
                  size: 18,
                ),
                label: Text(
                  '${pet.defaultName} · ${pet.label}',
                ),
                selected: _life.pet == pet,
                onSelected: (selected) {
                  if (selected) {
                    _selectPet(pet);
                  }
                },
              ),
          ],
        ),

        const SizedBox(height: 22),

        Card(
          child: Padding(
            padding: const EdgeInsets.all(17),
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.checklist_rounded,
                      color: _accent,
                      size: 29,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        '$completed de '
                            '${LifeMission.values.length} '
                            'misiones reclamadas hoy',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                LinearProgressIndicator(
                  value: completed /
                      LifeMission.values.length,
                  color: _accent,
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 10),

        Builder(
          builder: (context) {
            return FilledButton.icon(
              onPressed: () {
                DefaultTabController.of(context)
                    .animateTo(1);
              },
              icon: const Icon(
                Icons.checklist_rounded,
              ),
              label: const Text(
                'Ver misiones',
              ),
            );
          },
        ),

        const SizedBox(height: 10),

        Builder(
          builder: (context) {
            return OutlinedButton.icon(
              onPressed: () {
                setState(() {
                  _inventoryOnly = true;
                });

                DefaultTabController.of(context)
                    .animateTo(2);
              },
              icon: const Icon(
                Icons.checkroom_rounded,
              ),
              label: const Text(
                'Personalizar mi mascota',
              ),
            );
          },
        ),

        if (widget.legacyBuilder != null) ...[
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _openLegacy,
            icon: const Icon(
              Icons.emoji_events_outlined,
            ),
            label: const Text(
              'Mis logros y jardín anterior',
            ),
          ),
        ],

        const SizedBox(height: 20),

        Text(
          'Tu compañero siempre estará contigo. '
              'Descansar también forma parte '
              'de tu bienestar.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _muted,
            fontSize: 12,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  // ================================================
  // TARJETA DE MISION
  // ================================================

  Widget _missionCard(
      LifeMission mission,
      List<WellnessLog> logs,
      bool available,
      ) {
    final now = DateTime.now();

    final claimed = _life.isClaimed(
      mission,
      now,
    );

    final ready = available &&
        mission.isEligible(
          _kindsForDate(logs, now),
        );

    final color = _missionColor(
      mission,
    );

    final status = claimed
        ? 'Recompensa reclamada'
        : !available
        ? 'Registros no disponibles'
        : ready
        ? 'Recompensa disponible'
        : 'Esperando un registro de hoy';

    return Card(
      margin: const EdgeInsets.only(
        bottom: 11,
      ),
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 45,
                  height: 45,
                  decoration: BoxDecoration(
                    color: color.withValues(
                      alpha: 0.15,
                    ),
                    borderRadius:
                    BorderRadius.circular(14),
                  ),
                  child: Icon(
                    _missionIcon(mission),
                    color: _dark
                        ? Color.lerp(
                      color,
                      Colors.white,
                      0.4,
                    )
                        : color,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Text(
                        mission.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        status,
                        style: TextStyle(
                          color: _muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                if (claimed)
                  const Icon(
                    Icons.check_circle_rounded,
                    color: Color(0xFF328A68),
                  ),
              ],
            ),

            const SizedBox(height: 13),

            Wrap(
              spacing: 8,
              runSpacing: 7,
              children: [
                Chip(
                  avatar: Icon(
                    Icons.auto_awesome_rounded,
                    color: _accent,
                    size: 17,
                  ),
                  label: Text(
                    '+${mission.xp} XP',
                  ),
                ),
                Chip(
                  avatar: const Icon(
                    Icons.monetization_on_rounded,
                    color: Color(0xFFD1A13A),
                    size: 17,
                  ),
                  label: Text(
                    '+${mission.coins}',
                  ),
                ),
              ],
            ),

            if (!claimed) ...[
              const SizedBox(height: 7),
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonal(
                  onPressed: ready && !_saving
                      ? () => _claim(
                    mission,
                    logs,
                  )
                      : null,
                  child: const Text(
                    'Reclamar recompensa',
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  // ================================================
  // PESTANA MISIONES
  // ================================================

  Widget _missionsTab(
      AsyncSnapshot<List<WellnessLog>> snapshot,
      ) {
    final logs =
        snapshot.data ?? <WellnessLog>[];

    final available =
        snapshot.hasData && !snapshot.hasError;

    final completed =
    _life.dailyCompleted(DateTime.now());

    return ListView(
      key: const PageStorageKey('life_missions'),
      padding: const EdgeInsets.all(16),
      children: [
        _section(
          'Misiones diarias',
          subtitle:
          'Reclama recompensas por tus '
              'registros de bienestar.',
        ),

        const SizedBox(height: 18),

        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius:
            BorderRadius.circular(24),
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Color(0xFF9274E8),
                Color(0xFF5141AE),
              ],
            ),
          ),
          child: Column(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              const Icon(
                Icons.auto_awesome_rounded,
                color: Colors.white,
                size: 34,
              ),
              const SizedBox(height: 14),
              const Text(
                'Cada pequeño avance cuenta.',
                style: TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w800,
                  fontSize: 24,
                  height: 1.1,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                '$completed de 6 misiones reclamadas',
                style: const TextStyle(
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius:
                BorderRadius.circular(10),
                child: LinearProgressIndicator(
                  value: completed / 6,
                  minHeight: 8,
                  color: Colors.white,
                  backgroundColor: Colors.white24,
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 18),

        if (snapshot.hasError)
          Card(
            child: ListTile(
              title: const Text(
                'No se pudieron consultar '
                    'tus registros.',
              ),
              subtitle: const Text(
                'Tu experiencia guardada '
                    'no se ha perdido.',
              ),
              trailing: IconButton(
                tooltip: 'Reintentar',
                onPressed: () {
                  setState(() {
                    _logs = _service.watchLogs();
                  });
                },
                icon: const Icon(
                  Icons.refresh_rounded,
                ),
              ),
            ),
          )
        else if (!snapshot.hasData)
          const Padding(
            padding: EdgeInsets.only(
              bottom: 14,
            ),
            child: LinearProgressIndicator(),
          ),

        for (final mission
        in LifeMission.values)
          _missionCard(
            mission,
            logs,
            available,
          ),

        const SizedBox(height: 18),

        Text(
          'Cada misión puede reclamarse una vez '
              'al día. No necesitas superar cantidades '
              'ni realizar ejercicio adicional para '
              'obtener más recompensas.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _muted,
            fontSize: 12,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  // ================================================
  // TARJETA DE OBJETO
  // ================================================

  Widget _itemCard(LifeItem item) {
    final owned = _life.owns(item);

    final equipped =
    _life.isEquipped(item);

    final affordable =
        _life.coins >= item.price;

    final color = _itemColor(item);

    return Card(
      margin: const EdgeInsets.only(
        bottom: 11,
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            Row(
              children: [
                Container(
                  width: 58,
                  height: 58,
                  decoration: BoxDecoration(
                    color: color.withValues(
                      alpha: 0.13,
                    ),
                    borderRadius:
                    BorderRadius.circular(18),
                  ),
                  child: Icon(
                    _itemIcon(item),
                    color: _dark
                        ? Color.lerp(
                      color,
                      Colors.white,
                      0.4,
                    )
                        : color,
                    size: 32,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.label,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        item.description,
                        style: TextStyle(
                          color: _muted,
                          fontSize: 12,
                          height: 1.4,
                        ),
                      ),
                    ],
                  ),
                ),
                if (!owned)
                  Icon(
                    Icons.lock_outline_rounded,
                    color: _muted,
                    size: 19,
                  ),
              ],
            ),

            const SizedBox(height: 13),

            if (equipped)
              Row(
                mainAxisAlignment:
                MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.check_circle_rounded,
                    color: _accent,
                    size: 19,
                  ),
                  const SizedBox(width: 7),
                  Text(
                    'En uso',
                    style: TextStyle(
                      color: _accent,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              )
            else
              SizedBox(
                width: double.infinity,
                child: FilledButton.tonalIcon(
                  onPressed: _saving ||
                      (!owned && !affordable)
                      ? null
                      : () => _useItem(item),
                  icon: Icon(
                    owned
                        ? Icons.checkroom_rounded
                        : Icons.monetization_on_rounded,
                    size: 19,
                  ),
                  label: Text(
                    owned
                        ? 'Equipar'
                        : '${item.price} monedas',
                  ),
                ),
              ),

            if (!owned && !affordable)
              Padding(
                padding: const EdgeInsets.only(
                  top: 6,
                ),
                child: Text(
                  'Monedas insuficientes',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 11,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ================================================
  // PESTANA TIENDA E INVENTARIO
  // ================================================

  Widget _shopTab() {
    final items = LifeItem.values.where(
          (item) =>
      !_inventoryOnly ||
          _life.owns(item),
    ).toList();

    return ListView(
      key: const PageStorageKey('life_shop'),
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(
              child: _section(
                'Mi colección',
                subtitle:
                '${_life.inventory.length} de '
                    '${LifeItem.values.length} '
                    'objetos disponibles',
              ),
            ),
            _coinCounter(),
          ],
        ),

        const SizedBox(height: 17),

        LifePetArtwork(
          life: _life,
          reduceMotion: _reduced,
        ),

        const SizedBox(height: 17),

        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text(
                'Todos los objetos',
              ),
              selected: !_inventoryOnly,
              onSelected: (_) {
                setState(() {
                  _inventoryOnly = false;
                });
              },
            ),
            ChoiceChip(
              label: const Text(
                'Mi inventario',
              ),
              selected: _inventoryOnly,
              onSelected: (_) {
                setState(() {
                  _inventoryOnly = true;
                });
              },
            ),
          ],
        ),

        const SizedBox(height: 20),

        _section('Accesorios'),

        const SizedBox(height: 12),

        for (final item in items.where(
              (item) =>
          item.type ==
              LifeItemType.accessory,
        ))
          _itemCard(item),

        const SizedBox(height: 15),

        _section('Habitaciones'),

        const SizedBox(height: 12),

        for (final item in items.where(
              (item) =>
          item.type == LifeItemType.room,
        ))
          _itemCard(item),

        const SizedBox(height: 18),

        Text(
          'Las monedas de MobileFitness Life '
              'son virtuales y gratuitas. No pueden '
              'comprarse, retirarse ni convertirse '
              'en dinero real.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _muted,
            fontSize: 12,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  // ================================================
  // ESTADOS DE CARGA
  // ================================================

  Widget _notice(
      IconData icon,
      String title,
      String description, {
        Widget? action,
      }) {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(25),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              color: _accent,
              size: 49,
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context)
                  .textTheme
                  .titleLarge,
            ),
            const SizedBox(height: 10),
            Text(
              description,
              textAlign: TextAlign.center,
            ),
            if (action != null) ...[
              const SizedBox(height: 18),
              action,
            ],
          ],
        ),
      ),
    );
  }

  Widget _body() {
    if (!_authorized) {
      return _notice(
        Icons.lock_outline_rounded,
        'Sesión no disponible',
        'Debes iniciar sesión con una cuenta verificada.',
      );
    }

    if (_loading) {
      return Center(
        child: CircularProgressIndicator(
          color: _accent,
        ),
      );
    }

    if (_failed) {
      return _notice(
        Icons.error_outline_rounded,
        'No se pudo recuperar tu progreso',
        'Los datos existentes no serán '
            'sobrescritos.',
        action: FilledButton.icon(
          onPressed: _load,
          icon: const Icon(
            Icons.refresh_rounded,
          ),
          label: const Text('Reintentar'),
        ),
      );
    }

    return StreamBuilder<List<WellnessLog>>(
      stream: _logs,
      builder: (context, snapshot) {
        return Column(
          children: [
            if (_saving)
              LinearProgressIndicator(
                color: _accent,
                minHeight: 3,
              ),
            Expanded(
              child: AbsorbPointer(
                absorbing: _saving,
                child: TabBarView(
                  children: [
                    _petTab(),
                    _missionsTab(snapshot),
                    _shopTab(),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 3,
      child: PopScope(
        canPop: !_saving,
        child: Scaffold(
          backgroundColor: _dark
              ? const Color(0xFF181827)
              : const Color(0xFFF5F1FC),
          appBar: AppBar(
            title: const Text(
              'MobileFitness Life',
            ),
            actions: [
              if (widget.legacyBuilder != null)
                IconButton(
                  tooltip: 'Logros anteriores',
                  onPressed:
                  _authorized && !_saving
                      ? _openLegacy
                      : null,
                  icon: const Icon(
                    Icons.emoji_events_outlined,
                  ),
                ),
            ],
            bottom: TabBar(
              labelColor: _accent,
              indicatorColor: _accent,
              tabs: const [
                Tab(
                  icon: Icon(
                    Icons.pets_rounded,
                  ),
                  text: 'Mi mascota',
                ),
                Tab(
                  icon: Icon(
                    Icons.checklist_rounded,
                  ),
                  text: 'Misiones',
                ),
                Tab(
                  icon: Icon(
                    Icons.shopping_bag_outlined,
                  ),
                  text: 'Tienda',
                ),
              ],
            ),
          ),
          body: SafeArea(
            top: false,
            child: _body(),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _dateTimer?.cancel();

    unawaited(
      _subscription?.cancel(),
    );

    super.dispose();
  }
}

// ==================================================
// DIALOGO PARA CAMBIAR NOMBRE
// ==================================================

class _PetNameDialog extends StatefulWidget {
  final String initialName;

  const _PetNameDialog({
    required this.initialName,
  });

  @override
  State<_PetNameDialog> createState() =>
      _PetNameDialogState();
}

class _PetNameDialogState
    extends State<_PetNameDialog> {
  final _form = GlobalKey<FormState>();

  late final TextEditingController _name;

  @override
  void initState() {
    super.initState();

    _name = TextEditingController(
      text: widget.initialName,
    );
  }

  void _finish() {
    if (!_form.currentState!.validate()) {
      return;
    }

    Navigator.pop(
      context,
      _name.text.trim(),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text(
        'Nombre de mi mascota',
      ),
      scrollable: true,
      content: Form(
        key: _form,
        child: TextFormField(
          controller: _name,
          autofocus: true,
          maxLength: 24,
          textCapitalization:
          TextCapitalization.words,
          decoration: const InputDecoration(
            labelText: 'Nombre',
            prefixIcon: Icon(
              Icons.pets_rounded,
            ),
          ),
          validator: (value) {
            final name =
                value?.trim() ?? '';

            if (name.isEmpty) {
              return 'Escribe un nombre.';
            }

            if (name.length > 24) {
              return 'Máximo 24 caracteres.';
            }

            return null;
          },
          onFieldSubmitted: (_) => _finish(),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () =>
              Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _finish,
          child: const Text('Guardar'),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _name.dispose();

    super.dispose();
  }
}