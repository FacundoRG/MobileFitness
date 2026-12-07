import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../core/services/firestore_service.dart';

import '../life/life_models.dart';
import '../life/life_storage.dart';

import '../organization/organization_models.dart';
import '../organization/private_collection.dart';

import '../planner/planner_screen.dart';
import '../rewards/rewards_screen.dart';

import 'notification_models.dart';
import 'notification_center_service.dart';

// ==================================================
// CENTRO DE NOTIFICACIONES
// ==================================================

class NotificationCenterScreen extends StatefulWidget {
  final WidgetBuilder? legacyBuilder;

  const NotificationCenterScreen({
    super.key,
    this.legacyBuilder,
  });

  @override
  State<NotificationCenterScreen> createState() =>
      _NotificationCenterScreenState();
}

class _NotificationCenterScreenState
    extends State<NotificationCenterScreen> {
  final _auth = FirebaseAuth.instance;

  final _service =
      NotificationCenterService.instance;

  late final String? _uid;

  NotificationCenterStorage? _storage;

  StreamSubscription<User?>? _subscription;

  NotificationCenterData _data =
  NotificationCenterData.initial();

  bool _loading = true;
  bool _busy = false;
  bool _failed = false;
  bool _invalidSession = false;
  bool _unreadOnly = false;

  int? _pending;

  String? _refreshWarning;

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

  Color get _surface =>
      Theme.of(context).colorScheme.surface;

  Color get _foreground =>
      Theme.of(context).colorScheme.onSurface;

  Color get _muted =>
      Theme.of(context).colorScheme.onSurfaceVariant;

  // ================================================
  // INICIALIZACION
  // ================================================

  @override
  void initState() {
    super.initState();

    _uid = _auth.currentUser?.uid;

    final uid = _uid;

    if (uid != null) {
      _storage = NotificationCenterStorage(
        uid: uid,
      );
    }

    _subscription = _auth.userChanges().listen(
          (user) {
        if (!mounted) return;

        if (user?.uid != _uid ||
            user?.emailVerified != true) {
          setState(() {
            _invalidSession = true;
            _data =
                NotificationCenterData.initial();
          });
        }
      },
    );

    unawaited(_load());
  }

  void _message(String message) {
    if (!mounted || !_authorized) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
      ),
    );
  }

  Future<void> _load() async {
    final storage = _storage;

    if (!_authorized || storage == null) {
      if (mounted) {
        setState(() => _loading = false);
      }

      return;
    }

    setState(() {
      _loading = true;
      _failed = false;
    });

    try {
      final data = await storage.load();

      if (!mounted || !_authorized) return;

      setState(() {
        _data = data;
      });
    } catch (_) {
      if (mounted && _authorized) {
        setState(() => _failed = true);
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }

    if (mounted && !_failed && _authorized) {
      await _refresh();
    }
  }

  // ================================================
  // GUARDAR ESTADO
  // ================================================

  Future<bool> _persist(
      NotificationCenterData data,
      ) async {
    final storage = _storage;

    if (!_authorized || storage == null) {
      return false;
    }

    await storage.save(data);

    if (!mounted || !_authorized) {
      return false;
    }

    setState(() {
      _data = data;
    });

    return true;
  }

  Future<void> _save(
      NotificationCenterData data,
      ) async {
    if (_busy || !_authorized || _failed) {
      return;
    }

    setState(() => _busy = true);

    try {
      await _persist(data);
    } catch (_) {
      _message(
        'No se pudieron guardar los cambios.',
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // ================================================
  // RECUPERAR EVENTOS PERSONALES
  // ================================================

  Future<List<PersonalEvent>> _loadEvents() {
    final uid = _uid;

    if (!_authorized || uid == null) {
      throw StateError('Sesión no disponible.');
    }

    return PrivateCollectionStore<PersonalEvent>(
      uid: uid,
      namespace: 'personal_events',
      decode: PersonalEvent.fromMap,
      encode: (event) => event.toMap(),
    ).load();
  }

  List<CenterNotice> _calendarNotices(
      List<PersonalEvent> events,
      ) {
    final now = DateTime.now();

    final result = <CenterNotice>[];

    for (var i = 0; i < 7; i++) {
      final day = organizationAddDays(now, i);

      for (final event
      in eventsForDate(events, day)) {
        final time = DateTime(
          day.year,
          day.month,
          day.day,
          event.minuteOfDay ~/ 60,
          event.minuteOfDay % 60,
        );

        if (time.isBefore(now)) {
          continue;
        }

        final date = centerDateKey(day);

        result.add(
          CenterNotice(
            id: 'event|${event.id}|$date|'
                '${event.minuteOfDay}|${event.title}',
            kind: CenterNoticeKind.event,
            title: 'Evento programado',
            description:
            '${event.title}\n'
                '$date · ${event.timeLabel}',
            detectedAt: now,
          ),
        );
      }
    }

    return result;
  }

  // ================================================
  // CONSULTAR RECOMPENSAS DE LA MASCOTA
  // ================================================

  Future<List<CenterNotice>> _rewardNotices() async {
    final uid = _uid;

    if (!_authorized ||
        uid == null ||
        !_data.rewardNotices) {
      return [];
    }

    final life = await LifeStorage(
      uid: uid,
    ).load();

    final logs = await FirestoreService()
        .watchLogs()
        .first
        .timeout(
      const Duration(seconds: 8),
    );

    final now = DateTime.now();

    final date = lifeDateKey(now);

    final kinds = logs
        .where(
          (log) =>
      log.day == date &&
          log.value > 0,
    )
        .map((log) => log.kind.name)
        .toSet();

    return [
      for (final mission in LifeMission.values)
        if (!life.isClaimed(mission, now) &&
            mission.isEligible(kinds))
          CenterNotice(
            id: 'reward|${mission.claimKey(now)}',
            kind: CenterNoticeKind.reward,
            title: 'Recompensa disponible',
            description:
            '${mission.title}\n'
                '+${mission.xp} XP · '
                '+${mission.coins} monedas',
            detectedAt: now,
          ),
    ];
  }

  // ================================================
  // ACTUALIZAR BANDEJA
  // ================================================

  Future<void> _refresh() async {
    final uid = _uid;

    if (!_authorized ||
        uid == null ||
        _busy ||
        _failed) {
      return;
    }

    setState(() {
      _busy = true;
      _refreshWarning = null;
    });

    final incoming = <CenterNotice>[];
    final warnings = <String>[];

    try {
      try {
        final events = await _loadEvents();

        incoming.addAll(
          _calendarNotices(events),
        );
      } catch (_) {
        warnings.add(
          'No se pudo consultar el calendario.',
        );
      }

      try {
        incoming.addAll(
          await _rewardNotices(),
        );
      } catch (_) {
        warnings.add(
          'No se pudieron consultar las misiones.',
        );
      }

      if (!mounted || !_authorized) return;

      if (incoming.isNotEmpty) {
        await _persist(
          _data.mergeNotices(incoming),
        );
      }

      int? pending;

      try {
        pending =
        await _service.pendingCount(uid);
      } catch (_) {
        warnings.add(
          'No se pudo verificar la programación.',
        );
      }

      if (!mounted || !_authorized) return;

      setState(() {
        _pending = pending;
        _refreshWarning = warnings.isEmpty
            ? null
            : warnings.join('\n');
      });
    } catch (_) {
      if (mounted && _authorized) {
        setState(() {
          _refreshWarning =
          'No se pudo actualizar la bandeja.';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // ================================================
  // CONFIGURAR HORARIOS
  // ================================================

  Future<void> _pickTime(
      DailyReminder reminder,
      ) async {
    if (_busy || !_authorized) return;

    final result = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: reminder.minuteOfDay ~/ 60,
        minute: reminder.minuteOfDay % 60,
      ),
    );

    if (!mounted ||
        !_authorized ||
        result == null) {
      return;
    }

    await _save(
      _data.updateReminder(
        reminder.copyWith(
          minuteOfDay:
          result.hour * 60 +
              result.minute,
        ),
      ),
    );
  }

  // ================================================
  // APLICAR RECORDATORIOS EN ANDROID
  // ================================================

  Future<void> _apply() async {
    final uid = _uid;

    if (_busy ||
        !_authorized ||
        uid == null) {
      return;
    }

    setState(() => _busy = true);

    try {
      final events = _data.eventAlerts
          ? await _loadEvents()
          : <PersonalEvent>[];

      await _service.apply(
        uid: uid,
        data: _data,
        events: events,
      );

      final pending =
      await _service.pendingCount(uid);

      if (!mounted || !_authorized) return;

      setState(() {
        _pending = pending;
      });

      _message(
        '$pending recordatorios programados.',
      );
    } catch (_) {
      if (!mounted || !_authorized) return;

      setState(() {
        _pending = null;
      });

      _message(
        'No se pudo aplicar la programación. '
            'Comprueba los permisos y vuelve a intentar.',
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // ================================================
  // NOTIFICACION DE PRUEBA
  // ================================================

  Future<void> _test() async {
    final uid = _uid;

    if (_busy ||
        !_authorized ||
        uid == null) {
      return;
    }

    setState(() => _busy = true);

    try {
      await _service.sendTest(uid);

      _message(
        'Aviso de prueba solicitado a Android.',
      );
    } catch (_) {
      _message(
        'No se pudo enviar el aviso. '
            'Revisa el permiso de notificaciones.',
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // ================================================
  // DESACTIVAR TODOS LOS NUEVOS AVISOS
  // ================================================

  Future<void> _disableAll() async {
    if (_busy || !_authorized) return;

    final uid = _uid;

    if (uid == null) return;

    setState(() => _busy = true);

    try {
      await _service.cancelForUser(uid);

      final updated = _data.copyWith(
        reminders: [
          for (final item in _data.reminders)
            item.copyWith(enabled: false),
        ],
        eventAlerts: false,
      );

      await _persist(updated);

      if (!mounted || !_authorized) return;

      setState(() {
        _pending = 0;
      });

      _message(
        'Recordatorios nuevos desactivados.',
      );
    } catch (_) {
      _message(
        'No se pudo completar la desactivación.',
      );
    } finally {
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  // ================================================
  // ABRIR AVISO
  // ================================================

  Future<void> _openNotice(
      CenterNotice notice,
      ) async {
    if (_busy || !_authorized) return;

    await _save(
      _data.markRead(notice.id),
    );

    if (!mounted || !_authorized) return;

    final Widget? destination =
    switch (notice.kind) {
      CenterNoticeKind.event =>
      const PlannerScreen(),

      CenterNoticeKind.reward =>
      const RewardsScreen(),

      CenterNoticeKind.system => null,
    };

    if (destination == null) return;

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => destination,
      ),
    );

    if (mounted && _authorized) {
      await _refresh();
    }
  }

  // ================================================
  // CONFIGURACION ANTERIOR
  // ================================================

  Future<void> _openLegacy() async {
    final builder = widget.legacyBuilder;

    if (builder == null ||
        !_authorized ||
        _busy) {
      return;
    }

    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: builder,
      ),
    );

    if (mounted && _authorized) {
      await _refresh();
    }
  }

  // ================================================
  // ICONOS Y COLORES
  // ================================================

  IconData _categoryIcon(
      ReminderCategory category,
      ) {
    return switch (category) {
      ReminderCategory.water =>
      Icons.water_drop_rounded,
      ReminderCategory.nutrition =>
      Icons.restaurant_rounded,
      ReminderCategory.workout =>
      Icons.fitness_center_rounded,
      ReminderCategory.sleep =>
      Icons.bedtime_rounded,
      ReminderCategory.calendar =>
      Icons.calendar_month_rounded,
    };
  }

  Color _categoryColor(
      ReminderCategory category,
      ) {
    return switch (category) {
      ReminderCategory.water =>
      const Color(0xFF3980CF),
      ReminderCategory.nutrition =>
      const Color(0xFF328A68),
      ReminderCategory.workout =>
      const Color(0xFF7955D9),
      ReminderCategory.sleep =>
      const Color(0xFF8071BC),
      ReminderCategory.calendar =>
      const Color(0xFFC18A42),
    };
  }

  IconData _noticeIcon(
      CenterNoticeKind kind,
      ) {
    return switch (kind) {
      CenterNoticeKind.event =>
      Icons.calendar_month_rounded,
      CenterNoticeKind.reward =>
      Icons.emoji_events_rounded,
      CenterNoticeKind.system =>
      Icons.info_outline_rounded,
    };
  }

  Color _noticeColor(
      CenterNoticeKind kind,
      ) {
    return switch (kind) {
      CenterNoticeKind.event =>
      const Color(0xFF7955D9),
      CenterNoticeKind.reward =>
      const Color(0xFFBB903E),
      CenterNoticeKind.system =>
      const Color(0xFF3980CF),
    };
  }

  Color _readable(Color color) {
    return _dark
        ? Color.lerp(
      color,
      Colors.white,
      0.4,
    )!
        : color;
  }

  // ================================================
  // COMPONENTE DE ICONO
  // ================================================

  Widget _iconBox(
      IconData icon,
      Color color,
      ) {
    return Container(
      width: 46,
      height: 46,
      decoration: BoxDecoration(
        borderRadius:
        BorderRadius.circular(15),
        color: color.withValues(
          alpha: 0.13,
        ),
      ),
      child: Icon(
        icon,
        color: _readable(color),
        size: 25,
      ),
    );
  }

  // ================================================
  // BANNER PRINCIPAL
  // ================================================

  Widget _hero() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius:
        BorderRadius.circular(25),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF8B70E4),
            Color(0xFF5141AE),
          ],
        ),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF7955D9)
                .withValues(alpha: 0.18),
            blurRadius: 20,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: Row(
        children: [
          const Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  'NOTIFICATION CENTER',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 1,
                  ),
                ),
                SizedBox(height: 12),
                Text(
                  'Todo a tu ritmo.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 27,
                    fontWeight: FontWeight.w800,
                    height: 1.1,
                  ),
                ),
                SizedBox(height: 10),
                Text(
                  'Tú decides cuándo recibir '
                      'tus recordatorios.',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 75,
            height: 75,
            decoration: BoxDecoration(
              color: Colors.white.withValues(
                alpha: 0.13,
              ),
              borderRadius:
              BorderRadius.circular(24),
            ),
            child: const Icon(
              Icons.notifications_active_rounded,
              color: Colors.white,
              size: 42,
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
      String title,
      String description,
      ) {
    return Column(
      crossAxisAlignment:
      CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            color: _foreground,
            fontSize: 20,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          description,
          style: TextStyle(
            color: _muted,
            fontSize: 12,
            height: 1.4,
          ),
        ),
      ],
    );
  }

  // ================================================
  // TARJETA DE AVISO
  // ================================================

  Widget _noticeCard(
      CenterNotice notice,
      ) {
    return Card(
      margin: const EdgeInsets.only(
        bottom: 10,
      ),
      color: _surface,
      child: InkWell(
        borderRadius:
        BorderRadius.circular(18),
        onTap: () => _openNotice(notice),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              _iconBox(
                _noticeIcon(notice.kind),
                _noticeColor(notice.kind),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment:
                  CrossAxisAlignment.start,
                  children: [
                    Text(
                      notice.title,
                      style: TextStyle(
                        fontWeight: notice.read
                            ? FontWeight.w600
                            : FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      notice.description,
                      style: TextStyle(
                        color: _muted,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Detectado: '
                          '${centerDateKey(notice.detectedAt)}',
                      style: TextStyle(
                        color: _muted,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (!notice.read)
                Container(
                  width: 8,
                  height: 8,
                  margin: const EdgeInsets.only(
                    top: 7,
                  ),
                  decoration: BoxDecoration(
                    color: _accent,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ================================================
  // PESTANA BANDEJA
  // ================================================

  Widget _inbox() {
    final notices = _data.notices.where(
          (notice) =>
      !_unreadOnly || !notice.read,
    ).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _hero(),

        const SizedBox(height: 22),

        _section(
          'Mis avisos',
          '${_data.unreadCount} avisos sin leer.',
        ),

        const SizedBox(height: 10),

        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            ChoiceChip(
              label: const Text('Todos'),
              selected: !_unreadOnly,
              onSelected: (_) {
                setState(() {
                  _unreadOnly = false;
                });
              },
            ),
            ChoiceChip(
              label: const Text('Sin leer'),
              selected: _unreadOnly,
              onSelected: (_) {
                setState(() {
                  _unreadOnly = true;
                });
              },
            ),
            TextButton.icon(
              onPressed: _data.unreadCount == 0
                  ? null
                  : () => _save(
                _data.markAllRead(),
              ),
              icon: const Icon(
                Icons.done_all_rounded,
                size: 18,
              ),
              label: const Text('Leer todos'),
            ),
          ],
        ),

        const SizedBox(height: 12),

        if (_refreshWarning != null)
          Card(
            child: ListTile(
              leading: const Icon(
                Icons.info_outline_rounded,
              ),
              title: Text(
                _refreshWarning!,
              ),
              trailing: IconButton(
                tooltip: 'Reintentar',
                onPressed: _busy
                    ? null
                    : _refresh,
                icon: const Icon(
                  Icons.refresh_rounded,
                ),
              ),
            ),
          ),

        if (notices.isEmpty)
          _empty(
            Icons.notifications_none_rounded,
            'Estás al día',
            'Aquí aparecerán los avisos '
                'detectados por MobileFitness.',
          ),

        for (final notice in notices)
          _noticeCard(notice),

        const SizedBox(height: 20),

        OutlinedButton.icon(
          onPressed: _busy
              ? null
              : _refresh,
          icon: const Icon(
            Icons.refresh_rounded,
          ),
          label: const Text(
            'Actualizar bandeja',
          ),
        ),

        const SizedBox(height: 14),

        Text(
          'Los avisos internos son un historial '
              'de eventos y recompensas detectados. '
              'No confirman la entrega de '
              'notificaciones de Android.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _muted,
            fontSize: 11,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  // ================================================
  // TARJETA DE RECORDATORIO
  // ================================================

  Widget _reminderCard(
      DailyReminder reminder,
      ) {
    final color = _categoryColor(
      reminder.category,
    );

    return Card(
      color: _surface,
      margin: const EdgeInsets.only(
        bottom: 10,
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                _iconBox(
                  _categoryIcon(
                    reminder.category,
                  ),
                  color,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment:
                    CrossAxisAlignment.start,
                    children: [
                      Text(
                        reminder.category.label,
                        style: const TextStyle(
                          fontWeight:
                          FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        reminder.enabled
                            ? 'Activado en preferencias'
                            : 'Desactivado',
                        style: TextStyle(
                          color: _muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: reminder.enabled,
                  onChanged: _busy
                      ? null
                      : (value) {
                    _save(
                      _data.updateReminder(
                        reminder.copyWith(
                          enabled: value,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ),
            const Divider(),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                Icons.access_time_rounded,
                color: _readable(color),
              ),
              title: Text(
                reminder.timeLabel,
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 20,
                ),
              ),
              subtitle: const Text(
                'Horario diario',
              ),
              trailing: const Icon(
                Icons.edit_outlined,
                size: 20,
              ),
              onTap: _busy
                  ? null
                  : () => _pickTime(reminder),
            ),
          ],
        ),
      ),
    );
  }

  // ================================================
  // ESTADO DE PROGRAMACION
  // ================================================

  Widget _scheduleStatus() {
    final pending = _pending;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _accent.withValues(
          alpha: 0.09,
        ),
        borderRadius:
        BorderRadius.circular(20),
      ),
      child: Row(
        children: [
          Icon(
            Icons.schedule_rounded,
            color: _accent,
            size: 30,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  pending == null
                      ? 'Programación sin verificar'
                      : '$pending avisos pendientes '
                      'en Android',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  'Pulsa Aplicar para actualizar '
                      'los horarios guardados.',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ================================================
  // PESTANA RECORDATORIOS
  // ================================================

  Widget _reminders() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _section(
          'Mis recordatorios',
          'Personaliza las categorías y horarios.',
        ),

        const SizedBox(height: 18),

        _scheduleStatus(),

        const SizedBox(height: 20),

        for (final reminder
        in _data.reminders)
          _reminderCard(reminder),

        const SizedBox(height: 15),

        _section(
          'Calendario y recompensas',
          'Configura tus avisos adicionales.',
        ),

        const SizedBox(height: 10),

        Card(
          child: SwitchListTile(
            secondary: Icon(
              Icons.event_available_outlined,
              color: _accent,
            ),
            title: const Text(
              'Avisos de eventos',
            ),
            subtitle: const Text(
              'Programa los próximos siete días '
                  'al pulsar Aplicar.',
            ),
            value: _data.eventAlerts,
            onChanged: _busy
                ? null
                : (value) {
              _save(
                _data.copyWith(
                  eventAlerts: value,
                ),
              );
            },
          ),
        ),

        Card(
          child: SwitchListTile(
            secondary: const Icon(
              Icons.emoji_events_outlined,
              color: Color(0xFFBB903E),
            ),
            title: const Text(
              'Misiones y recompensas',
            ),
            subtitle: const Text(
              'Mostrar avisos nuevos en la bandeja.',
            ),
            value: _data.rewardNotices,
            onChanged: _busy
                ? null
                : (value) {
              _save(
                _data.copyWith(
                  rewardNotices: value,
                ),
              );
            },
          ),
        ),

        const SizedBox(height: 20),

        FilledButton.icon(
          onPressed: _busy ? null : _apply,
          icon: const Icon(
            Icons.save_outlined,
          ),
          label: const Text(
            'Aplicar recordatorios',
          ),
        ),

        const SizedBox(height: 10),

        OutlinedButton.icon(
          onPressed: _busy ? null : _test,
          icon: const Icon(
            Icons.notifications_active_outlined,
          ),
          label: const Text(
            'Enviar notificación de prueba',
          ),
        ),

        const SizedBox(height: 10),

        OutlinedButton.icon(
          onPressed: _busy
              ? null
              : _disableAll,
          icon: const Icon(
            Icons.notifications_off_outlined,
          ),
          label: const Text(
            'Desactivar nuevos recordatorios',
          ),
        ),

        const SizedBox(height: 18),

        Text(
          'Los cambios de horarios requieren pulsar '
              'Aplicar. Android puede retrasar los avisos. '
              'Si modificas eventos o cambias de zona '
              'horaria, actualiza la programación.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _muted,
            fontSize: 12,
            height: 1.5,
          ),
        ),

        if (widget.legacyBuilder != null) ...[
          const SizedBox(height: 24),
          const Divider(),
          OutlinedButton.icon(
            onPressed: _busy
                ? null
                : _openLegacy,
            icon: const Icon(
              Icons.settings_outlined,
            ),
            label: const Text(
              'Configuración anterior',
            ),
          ),
        ],
      ],
    );
  }

  // ================================================
  // ESTADOS VACIOS
  // ================================================

  Widget _empty(
      IconData icon,
      String title,
      String description,
      ) {
    return Container(
      padding: const EdgeInsets.all(25),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius:
        BorderRadius.circular(23),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            color: _accent,
            size: 47,
          ),
          const SizedBox(height: 15),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 18,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: _muted,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  // ================================================
  // CONTENIDO PRINCIPAL
  // ================================================

  Widget _body() {
    if (!_authorized) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: _empty(
            Icons.lock_outline_rounded,
            'Sesión no disponible',
            'Inicia sesión con una cuenta verificada.',
          ),
        ),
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
      return Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            children: [
              _empty(
                Icons.error_outline_rounded,
                'No se pudieron cargar los avisos',
                'Tus datos existentes no se '
                    'sobrescribirán.',
              ),
              const SizedBox(height: 15),
              FilledButton(
                onPressed: _load,
                child: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: [
        if (_busy)
          LinearProgressIndicator(
            minHeight: 3,
            color: _accent,
          ),
        Expanded(
          child: AbsorbPointer(
            absorbing: _busy,
            child: TabBarView(
              children: [
                _inbox(),
                _reminders(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: PopScope(
        canPop: !_busy,
        child: Scaffold(
          backgroundColor: _dark
              ? const Color(0xFF181827)
              : const Color(0xFFF5F4FC),
          appBar: AppBar(
            title: const Text(
              'Notificaciones',
            ),
            actions: [
              IconButton(
                tooltip: 'Actualizar',
                onPressed: _busy ||
                    _loading ||
                    _failed ||
                    !_authorized
                    ? null
                    : _refresh,
                icon: const Icon(
                  Icons.refresh_rounded,
                ),
              ),
              if (widget.legacyBuilder != null)
                IconButton(
                  tooltip: 'Configuración anterior',
                  onPressed: _busy ||
                      !_authorized
                      ? null
                      : _openLegacy,
                  icon: const Icon(
                    Icons.settings_outlined,
                  ),
                ),
            ],
            bottom: TabBar(
              labelColor: _accent,
              indicatorColor: _accent,
              tabs: [
                Tab(
                  icon: const Icon(
                    Icons.inbox_outlined,
                  ),
                  text: _data.unreadCount > 0
                      ? 'Bandeja (${_data.unreadCount})'
                      : 'Bandeja',
                ),
                const Tab(
                  icon: Icon(
                    Icons.notifications_outlined,
                  ),
                  text: 'Recordatorios',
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
    unawaited(
      _subscription?.cancel(),
    );

    super.dispose();
  }
}