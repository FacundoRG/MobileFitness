import 'package:material_ui/material_ui.dart';

import '../organization/organization_models.dart';
import '../organization/private_collection.dart';

class PersonalEventsScreen extends StatefulWidget {
  final WidgetBuilder? legacyBuilder;

  const PersonalEventsScreen({
    super.key,
    this.legacyBuilder,
  });

  @override
  State<PersonalEventsScreen> createState() =>
      _PersonalEventsScreenState();
}

class _PersonalEventsScreenState
    extends State<PersonalEventsScreen> {
  late DateTime _week;

  late int _selectedDay;

  static const _days = [
    'Lun', 'Mar', 'Mié', 'Jue',
    'Vie', 'Sáb', 'Dom',
  ];

  static const _months = [
    'enero', 'febrero', 'marzo',
    'abril', 'mayo', 'junio',
    'julio', 'agosto', 'septiembre',
    'octubre', 'noviembre', 'diciembre',
  ];

  DateTime get _selectedDate =>
      organizationAddDays(
        _week,
        _selectedDay,
      );

  @override
  void initState() {
    super.initState();

    final now = DateTime.now();

    _week = organizationWeekStart(now);

    _selectedDay = now.weekday - 1;
  }

  String _dateLabel(DateTime date) {
    return '${date.day} de '
        '${_months[date.month - 1]}';
  }

  void _changeWeek(int direction) {
    setState(() {
      _week = organizationAddDays(
        _week,
        direction * 7,
      );
    });
  }

  void _today() {
    final now = DateTime.now();

    setState(() {
      _week = organizationWeekStart(now);
      _selectedDay = now.weekday - 1;
    });
  }

  // ================================================
  // CATEGORIAS
  // ================================================

  IconData _icon(EventCategory category) {
    return switch (category) {
      EventCategory.personal =>
      Icons.person_outline_rounded,
      EventCategory.workout =>
      Icons.fitness_center_rounded,
      EventCategory.nutrition =>
      Icons.restaurant_rounded,
      EventCategory.rest =>
      Icons.bedtime_rounded,
      EventCategory.study =>
      Icons.work_outline_rounded,
      EventCategory.other =>
      Icons.event_note_rounded,
    };
  }

  Color _color(
      BuildContext context,
      EventCategory category,
      ) {
    final color = switch (category) {
      EventCategory.personal =>
      const Color(0xFF7955D9),
      EventCategory.workout =>
      const Color(0xFF397DC4),
      EventCategory.nutrition =>
      const Color(0xFF328A68),
      EventCategory.rest =>
      const Color(0xFF7770C3),
      EventCategory.study =>
      const Color(0xFFB98542),
      EventCategory.other =>
      const Color(0xFF758398),
    };

    return Theme.of(context).brightness ==
        Brightness.dark
        ? Color.lerp(
      color,
      Colors.white,
      0.40,
    )!
        : color;
  }

  // ================================================
  // CREAR Y EDITAR EVENTOS
  // ================================================

  Future<void> _edit(
      BuildContext context,
      List<PersonalEvent> items,
      CollectionSave<PersonalEvent> save, {
        PersonalEvent? event,
      }) async {
    final result = await showDialog<PersonalEvent>(
      context: context,
      builder: (_) => _EventEditor(
        event: event,
        initialDate: _selectedDate,
        id: event?.id ??
            organizationNewId(
              'event',
              items.map((item) => item.id),
            ),
      ),
    );

    if (!mounted ||
        !context.mounted ||
        result == null) {
      return;
    }

    final updated = [...items];

    final index = updated.indexWhere(
          (item) => item.id == result.id,
    );

    if (index < 0) {
      updated.add(result);
    } else {
      updated[index] = result;
    }

    final saved = await save(updated);

    if (!mounted || !saved) return;

    setState(() {
      _week = organizationWeekStart(
        result.date,
      );

      _selectedDay =
          result.date.weekday - 1;
    });
  }

  // ================================================
  // ELIMINAR EVENTOS
  // ================================================

  Future<void> _delete(
      BuildContext context,
      PersonalEvent event,
      List<PersonalEvent> items,
      CollectionSave<PersonalEvent> save,
      ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'Eliminar evento',
        ),
        content: Text(
          event.weekly
              ? '¿Eliminar "${event.title}" y '
              'todas sus repeticiones semanales?'
              : '¿Eliminar "${event.title}"?',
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
            child: const Text('Eliminar'),
          ),
        ],
      ),
    );

    if (!mounted ||
        !context.mounted ||
        confirmed != true) {
      return;
    }

    await save(
      items
          .where(
            (item) => item.id != event.id,
      )
          .toList(),
    );
  }

  // ================================================
  // ENCABEZADO PRINCIPAL
  // ================================================

  Widget _hero(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(19),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF7955D9),
            Color(0xFF4941A0),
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
                  'CALENDARIO PRO',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 10,
                    letterSpacing: 1.2,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 10),
                Text(
                  'Un espacio para cada momento.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 25,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                SizedBox(height: 10),
                Text(
                  'Organiza tu tiempo a tu ritmo.',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Container(
            width: 70,
            height: 70,
            decoration: BoxDecoration(
              color: Colors.white.withValues(
                alpha: 0.14,
              ),
              borderRadius:
              BorderRadius.circular(23),
              border: Border.all(
                color: Colors.white24,
              ),
            ),
            child: const Icon(
              Icons.calendar_month_rounded,
              color: Colors.white,
              size: 40,
            ),
          ),
        ],
      ),
    );
  }

  // ================================================
  // BOTONES DE DIAS
  // ================================================

  Widget _dayButton(
      BuildContext context,
      int index,
      List<PersonalEvent> items,
      ) {
    final scheme =
        Theme.of(context).colorScheme;

    final date = organizationAddDays(
      _week,
      index,
    );

    final selected =
        _selectedDay == index;

    final count =
        eventsForDate(items, date).length;

    final today = organizationDateKey(date) ==
        organizationDateKey(DateTime.now());

    final foreground = selected
        ? scheme.onPrimary
        : scheme.onSurface;

    return Semantics(
      button: true,
      selected: selected,
      label:
      '${_dateLabel(date)}, $count eventos',
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius:
          BorderRadius.circular(14),
          onTap: () {
            setState(() {
              _selectedDay = index;
            });
          },
          child: AnimatedContainer(
            duration: MediaQuery.of(context)
                .disableAnimations
                ? Duration.zero
                : const Duration(
              milliseconds: 200,
            ),
            padding: const EdgeInsets.symmetric(
              vertical: 12,
              horizontal: 2,
            ),
            decoration: BoxDecoration(
              color: selected
                  ? scheme.primary
                  : scheme.primary.withValues(
                alpha: 0.05,
              ),
              borderRadius:
              BorderRadius.circular(14),
              border: Border.all(
                color: today
                    ? scheme.primary
                    : Colors.transparent,
              ),
            ),
            child: Column(
              children: [
                Text(
                  _days[index],
                  style: TextStyle(
                    color: foreground,
                    fontSize: 10,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${date.day}',
                  style: TextStyle(
                    color: foreground,
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  width: 5,
                  height: 5,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: count == 0
                        ? Colors.transparent
                        : selected
                        ? scheme.onPrimary
                        : scheme.primary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ================================================
  // SELECTOR SEMANAL
  // ================================================

  Widget _calendar(
      BuildContext context,
      List<PersonalEvent> items,
      ) {
    final end = organizationAddDays(
      _week,
      6,
    );

    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Semana anterior',
                  onPressed: () => _changeWeek(-1),
                  icon: const Icon(
                    Icons.chevron_left_rounded,
                  ),
                ),
                Expanded(
                  child: Text(
                    '${_dateLabel(_week)} '
                        '– ${_dateLabel(end)}, '
                        '${end.year}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Semana siguiente',
                  onPressed: () => _changeWeek(1),
                  icon: const Icon(
                    Icons.chevron_right_rounded,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final largeText =
                    MediaQuery.textScalerOf(context)
                        .scale(14) > 19;

                if (largeText ||
                    constraints.maxWidth < 280) {
                  return Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    alignment:
                    WrapAlignment.center,
                    children: [
                      for (var i = 0; i < 7; i++)
                        SizedBox(
                          width: 64,
                          child: _dayButton(
                            context,
                            i,
                            items,
                          ),
                        ),
                    ],
                  );
                }

                return Row(
                  children: [
                    for (var i = 0; i < 7; i++)
                      Expanded(
                        child: Padding(
                          padding:
                          const EdgeInsets.symmetric(
                            horizontal: 2,
                          ),
                          child: _dayButton(
                            context,
                            i,
                            items,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
            const SizedBox(height: 6),
            TextButton.icon(
              onPressed: _today,
              icon: const Icon(
                Icons.today_rounded,
                size: 18,
              ),
              label: const Text(
                'Volver a hoy',
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ================================================
  // TARJETA DE EVENTO
  // ================================================

  Widget _eventCard(
      BuildContext context,
      PersonalEvent event,
      List<PersonalEvent> items,
      CollectionSave<PersonalEvent> save,
      ) {
    final scheme =
        Theme.of(context).colorScheme;

    final color = _color(
      context,
      event.category,
    );

    return Card(
      margin: const EdgeInsets.only(
        bottom: 10,
      ),
      child: Padding(
        padding: const EdgeInsets.all(13),
        child: Row(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            Container(
              width: 45,
              height: 45,
              decoration: BoxDecoration(
                color: color.withValues(
                  alpha: 0.12,
                ),
                borderRadius:
                BorderRadius.circular(14),
              ),
              child: Icon(
                _icon(event.category),
                color: color,
                size: 23,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  Text(
                    event.timeLabel,
                    style: TextStyle(
                      color: color,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    event.title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    event.category.label,
                    style: TextStyle(
                      color:
                      scheme.onSurfaceVariant,
                      fontSize: 12,
                    ),
                  ),
                  if (event.weekly) ...[
                    const SizedBox(height: 7),
                    const Row(
                      children: [
                        Icon(
                          Icons.repeat_rounded,
                          size: 15,
                        ),
                        SizedBox(width: 5),
                        Expanded(
                          child: Text(
                            'Cada semana',
                            style: TextStyle(
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  if (event.notes.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(
                      event.notes,
                      style: TextStyle(
                        color:
                        scheme.onSurfaceVariant,
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            PopupMenuButton<String>(
              tooltip: 'Opciones del evento',
              onSelected: (action) {
                if (action == 'edit') {
                  _edit(
                    context,
                    items,
                    save,
                    event: event,
                  );
                } else if (action == 'delete') {
                  _delete(
                    context,
                    event,
                    items,
                    save,
                  );
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'edit',
                  child: Text('Editar'),
                ),
                PopupMenuItem(
                  value: 'delete',
                  child: Text('Eliminar'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ================================================
  // CONTENIDO PRINCIPAL
  // ================================================

  Widget _content(
      BuildContext context,
      List<PersonalEvent> items,
      CollectionSave<PersonalEvent> save,
      ) {
    final scheme =
        Theme.of(context).colorScheme;

    final events = eventsForDate(
      items,
      _selectedDate,
    );

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _hero(context),

        const SizedBox(height: 20),

        _calendar(context, items),

        const SizedBox(height: 20),

        Row(
          children: [
            Expanded(
              child: Text(
                _dateLabel(_selectedDate),
                style: const TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Text(
              '${events.length} eventos',
              style: TextStyle(
                color: scheme.primary,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        if (events.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(25),
              child: Column(
                children: [
                  Icon(
                    Icons.event_available_outlined,
                    size: 45,
                    color: scheme.primary,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'Tu día está libre',
                    style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Puedes añadir un evento o '
                        'disfrutar de tu tiempo libre.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),

        for (final event in events)
          _eventCard(
            context,
            event,
            items,
            save,
          ),

        const SizedBox(height: 15),

        FilledButton.icon(
          onPressed: () => _edit(
            context,
            items,
            save,
          ),
          icon: const Icon(Icons.add_rounded),
          label: const Text('Crear evento'),
        ),

        const SizedBox(height: 20),

        const Row(
          mainAxisAlignment:
          MainAxisAlignment.center,
          children: [
            Icon(
              Icons.save_outlined,
              size: 16,
            ),
            SizedBox(width: 7),
            Flexible(
              child: Text(
                'Guardado local · Sin conexión',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 11,
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return PrivateCollectionPage<PersonalEvent>(
      title: 'Mi calendario',
      namespace: 'personal_events',
      decode: PersonalEvent.fromMap,
      encode: (event) => event.toMap(),
      legacyLabel: 'Abrir agenda anterior',
      legacyBuilder: widget.legacyBuilder,
      builder: _content,
    );
  }
}

// ==================================================
// EDITOR DE EVENTOS
// ==================================================

class _EventEditor extends StatefulWidget {
  final PersonalEvent? event;
  final DateTime initialDate;
  final String id;

  const _EventEditor({
    required this.event,
    required this.initialDate,
    required this.id,
  });

  @override
  State<_EventEditor> createState() =>
      _EventEditorState();
}

class _EventEditorState
    extends State<_EventEditor> {
  final _form = GlobalKey<FormState>();

  late final TextEditingController _title;
  late final TextEditingController _notes;

  late DateTime _date;
  late TimeOfDay _time;
  late EventCategory _category;

  bool _weekly = false;

  @override
  void initState() {
    super.initState();

    final event = widget.event;

    _title = TextEditingController(
      text: event?.title ?? '',
    );

    _notes = TextEditingController(
      text: event?.notes ?? '',
    );

    _date =
        event?.date ?? widget.initialDate;

    final minutes =
        event?.minuteOfDay ?? 480;

    _time = TimeOfDay(
      hour: minutes ~/ 60,
      minute: minutes % 60,
    );

    _category =
        event?.category ??
            EventCategory.personal;

    _weekly = event?.weekly ?? false;
  }

  Future<void> _pickDate() async {
    final result = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(_date.year - 10),
      lastDate: DateTime(
        _date.year + 10,
        12,
        31,
      ),
    );

    if (!mounted || result == null) return;

    setState(() {
      _date = result;
    });
  }

  Future<void> _pickTime() async {
    final result = await showTimePicker(
      context: context,
      initialTime: _time,
    );

    if (!mounted || result == null) return;

    setState(() {
      _time = result;
    });
  }

  void _finish() {
    if (!_form.currentState!.validate()) {
      return;
    }

    Navigator.pop(
      context,
      PersonalEvent(
        id: widget.id,
        title: _title.text,
        date: _date,
        minuteOfDay:
        _time.hour * 60 + _time.minute,
        category: _category,
        notes: _notes.text,
        weekly: _weekly,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.event == null
            ? 'Nuevo evento'
            : 'Editar evento',
      ),
      scrollable: true,
      content: SizedBox(
        width: 380,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              TextFormField(
                controller: _title,
                maxLength: 80,
                textCapitalization:
                TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Nombre del evento',
                  prefixIcon: Icon(
                    Icons.event_note_rounded,
                  ),
                ),
                validator: (value) {
                  final text =
                      value?.trim() ?? '';

                  if (text.isEmpty) {
                    return 'Escribe un nombre.';
                  }

                  if (text.length > 80) {
                    return 'Máximo 80 caracteres.';
                  }

                  return null;
                },
              ),

              const SizedBox(height: 8),

              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.calendar_today_rounded,
                ),
                title: const Text('Fecha'),
                subtitle: Text(
                  organizationDateKey(_date),
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                ),
                onTap: _pickDate,
              ),

              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(
                  Icons.access_time_rounded,
                ),
                title: const Text('Horario'),
                subtitle: Text(
                  organizationTimeLabel(
                    _time.hour * 60 +
                        _time.minute,
                  ),
                ),
                trailing: const Icon(
                  Icons.chevron_right_rounded,
                ),
                onTap: _pickTime,
              ),

              const SizedBox(height: 14),

              const Text(
                'Categoría',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                ),
              ),

              const SizedBox(height: 9),

              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final category
                  in EventCategory.values)
                    ChoiceChip(
                      label: Text(category.label),
                      selected:
                      category == _category,
                      onSelected: (_) {
                        setState(() {
                          _category = category;
                        });
                      },
                    ),
                ],
              ),

              const SizedBox(height: 16),

              TextFormField(
                controller: _notes,
                minLines: 2,
                maxLines: 4,
                maxLength: 500,
                decoration: const InputDecoration(
                  labelText: 'Notas (opcional)',
                  alignLabelWithHint: true,
                ),
                validator: (value) {
                  if ((value ?? '').length > 500) {
                    return 'Máximo 500 caracteres.';
                  }

                  return null;
                },
              ),

              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                value: _weekly,
                title: const Text(
                  'Repetir cada semana',
                ),
                subtitle: const Text(
                  'Mismo día y horario.',
                ),
                onChanged: (value) {
                  setState(() {
                    _weekly = value;
                  });
                },
              ),

              if (widget.event?.weekly == true)
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'Los cambios se aplicarán '
                        'a toda la serie.',
                    style: TextStyle(
                      fontSize: 12,
                    ),
                  ),
                ),
            ],
          ),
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
    _title.dispose();
    _notes.dispose();

    super.dispose();
  }
}