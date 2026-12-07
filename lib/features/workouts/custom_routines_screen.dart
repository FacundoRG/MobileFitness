import 'package:material_ui/material_ui.dart';

import '../organization/organization_models.dart';
import '../organization/private_collection.dart';

class CustomRoutinesScreen extends StatefulWidget {
  final WidgetBuilder? legacyBuilder;

  const CustomRoutinesScreen({
    super.key,
    this.legacyBuilder,
  });

  @override
  State<CustomRoutinesScreen> createState() =>
      _CustomRoutinesScreenState();
}

class _CustomRoutinesScreenState
    extends State<CustomRoutinesScreen> {
  String _query = '';

  // ================================================
  // CREAR Y EDITAR RUTINAS
  // ================================================

  Future<void> _edit(
      BuildContext context,
      List<PersonalRoutine> items,
      CollectionSave<PersonalRoutine> save, {
        PersonalRoutine? routine,
      }) async {
    final result = await showDialog<PersonalRoutine>(
      context: context,
      builder: (_) => _RoutineEditor(
        routine: routine,
        id: routine?.id ??
            organizationNewId(
              'routine',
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

    await save(updated);
  }

  // ================================================
  // DUPLICAR RUTINAS
  // ================================================

  Future<void> _duplicate(
      PersonalRoutine routine,
      List<PersonalRoutine> items,
      CollectionSave<PersonalRoutine> save,
      ) async {
    final name = routine.name.length > 70
        ? routine.name.substring(0, 70)
        : routine.name;

    final copy = PersonalRoutine(
      id: organizationNewId(
        'routine',
        items.map((item) => item.id),
      ),
      name: '$name (copia)',
      notes: routine.notes,
      exercises: routine.exercises,
    );

    await save([
      ...items,
      copy,
    ]);
  }

  // ================================================
  // ELIMINAR RUTINAS
  // ================================================

  Future<void> _delete(
      BuildContext context,
      PersonalRoutine routine,
      List<PersonalRoutine> items,
      CollectionSave<PersonalRoutine> save,
      ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'Eliminar rutina',
        ),
        content: Text(
          '¿Quieres eliminar "${routine.name}"? '
              'Esto no borrará los registros de '
              'entrenamiento anteriores.',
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
            (item) => item.id != routine.id,
      )
          .toList(),
    );
  }

  // ================================================
  // ENCABEZADO VISUAL
  // ================================================

  Widget _hero(int count) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),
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
          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                const Text(
                  'TRAINING STUDIO',
                  style: TextStyle(
                    color: Colors.white70,
                    letterSpacing: 1.2,
                    fontSize: 10,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  'Entrena a tu manera.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  'Organiza tus propios ejercicios.',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 15),
                Text(
                  '$count rutinas guardadas',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 76,
            height: 76,
            decoration: BoxDecoration(
              color: Colors.white.withValues(
                alpha: 0.13,
              ),
              borderRadius:
              BorderRadius.circular(24),
            ),
            child: const Icon(
              Icons.fitness_center_rounded,
              color: Colors.white,
              size: 45,
            ),
          ),
        ],
      ),
    );
  }

  // ================================================
  // TARJETA DE RUTINA
  // ================================================

  Widget _routineCard(
      BuildContext context,
      PersonalRoutine routine,
      List<PersonalRoutine> items,
      CollectionSave<PersonalRoutine> save,
      ) {
    final scheme =
        Theme.of(context).colorScheme;

    return Card(
      key: ValueKey(routine.id),
      margin: const EdgeInsets.only(
        bottom: 12,
      ),
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        tilePadding:
        const EdgeInsets.all(14),
        childrenPadding:
        const EdgeInsets.fromLTRB(
          15, 0, 15, 15,
        ),
        leading: Container(
          width: 45,
          height: 45,
          decoration: BoxDecoration(
            color: scheme.primary.withValues(
              alpha: 0.12,
            ),
            borderRadius:
            BorderRadius.circular(14),
          ),
          child: Icon(
            Icons.fitness_center_rounded,
            color: scheme.primary,
          ),
        ),
        title: Text(
          routine.name,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
          ),
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(
            top: 6,
          ),
          child: Text(
            '${routine.exercises.length} ejercicios'
                ' · ${routine.totalSets} series',
          ),
        ),
        children: [
          if (routine.notes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(
                bottom: 12,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  routine.notes,
                  style: TextStyle(
                    color:
                    scheme.onSurfaceVariant,
                  ),
                ),
              ),
            ),

          for (var i = 0;
          i < routine.exercises.length;
          i++)
            Container(
              margin: const EdgeInsets.only(
                bottom: 8,
              ),
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                color: scheme.primary.withValues(
                  alpha: 0.05,
                ),
                borderRadius:
                BorderRadius.circular(14),
              ),
              child: Row(
                crossAxisAlignment:
                CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 15,
                    backgroundColor:
                    scheme.primary.withValues(
                      alpha: 0.12,
                    ),
                    child: Text(
                      '${i + 1}',
                      style: TextStyle(
                        color: scheme.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment:
                      CrossAxisAlignment.start,
                      children: [
                        Text(
                          routine.exercises[i].name,
                          style: const TextStyle(
                            fontWeight:
                            FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '${routine.exercises[i].sets} series × '
                              '${routine.exercises[i].repetitions} rep.',
                          style: TextStyle(
                            color:
                            scheme.onSurfaceVariant,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Descanso: '
                              '${routine.exercises[i].restSeconds} s',
                          style: TextStyle(
                            color:
                            scheme.onSurfaceVariant,
                            fontSize: 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

          const SizedBox(height: 8),

          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              TextButton.icon(
                onPressed: () => _edit(
                  context,
                  items,
                  save,
                  routine: routine,
                ),
                icon: const Icon(
                  Icons.edit_outlined,
                  size: 18,
                ),
                label: const Text('Editar'),
              ),

              TextButton.icon(
                onPressed: () => _duplicate(
                  routine,
                  items,
                  save,
                ),
                icon: const Icon(
                  Icons.copy_rounded,
                  size: 18,
                ),
                label: const Text('Duplicar'),
              ),

              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: scheme.error,
                ),
                onPressed: () => _delete(
                  context,
                  routine,
                  items,
                  save,
                ),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  size: 18,
                ),
                label: const Text('Eliminar'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ================================================
  // CONTENIDO PRINCIPAL
  // ================================================

  Widget _content(
      BuildContext context,
      List<PersonalRoutine> items,
      CollectionSave<PersonalRoutine> save,
      ) {
    final scheme =
        Theme.of(context).colorScheme;

    final search =
    _query.trim().toLowerCase();

    final routines = items.where((routine) {
      return routine.name
          .toLowerCase()
          .contains(search) ||
          routine.exercises.any(
                (exercise) => exercise.name
                .toLowerCase()
                .contains(search),
          );
    }).toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _hero(items.length),

        const SizedBox(height: 20),

        FilledButton.icon(
          onPressed: () => _edit(
            context,
            items,
            save,
          ),
          icon: const Icon(Icons.add_rounded),
          label: const Text(
            'Crear nueva rutina',
          ),
        ),

        const SizedBox(height: 18),

        TextField(
          onChanged: (value) {
            setState(() {
              _query = value;
            });
          },
          decoration: const InputDecoration(
            hintText: 'Buscar rutina o ejercicio...',
            prefixIcon: Icon(
              Icons.search_rounded,
            ),
          ),
        ),

        const SizedBox(height: 20),

        Text(
          '${routines.length} rutinas',
          style: const TextStyle(
            fontSize: 19,
            fontWeight: FontWeight.w800,
          ),
        ),

        const SizedBox(height: 12),

        if (routines.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(26),
              child: Column(
                children: [
                  Icon(
                    Icons.fitness_center_rounded,
                    color: scheme.primary,
                    size: 46,
                  ),
                  const SizedBox(height: 15),
                  Text(
                    items.isEmpty
                        ? 'Crea tu primera rutina'
                        : 'No encontramos rutinas',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 9),
                  Text(
                    items.isEmpty
                        ? 'Añade tus ejercicios y '
                        'organiza el entrenamiento.'
                        : 'Prueba otra búsqueda.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),

        for (final routine in routines)
          _routineCard(
            context,
            routine,
            items,
            save,
          ),

        const SizedBox(height: 20),

        Text(
          'Las rutinas se guardan en este dispositivo. '
              'Adapta los ejercicios y descansos '
              'a tus capacidades personales.',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: scheme.onSurfaceVariant,
            fontSize: 12,
            height: 1.5,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return PrivateCollectionPage<PersonalRoutine>(
      title: 'Mis rutinas',
      namespace: 'custom_routines',
      decode: PersonalRoutine.fromMap,
      encode: (routine) => routine.toMap(),
      legacyLabel: 'Entrenamientos y deportes',
      legacyBuilder: widget.legacyBuilder,
      builder: _content,
    );
  }
}

// ==================================================
// EDITOR DE RUTINAS
// ==================================================

class _RoutineEditor extends StatefulWidget {
  final PersonalRoutine? routine;
  final String id;

  const _RoutineEditor({
    required this.routine,
    required this.id,
  });

  @override
  State<_RoutineEditor> createState() =>
      _RoutineEditorState();
}

class _RoutineEditorState
    extends State<_RoutineEditor> {
  final _form = GlobalKey<FormState>();

  late final TextEditingController _name;
  late final TextEditingController _notes;

  late final List<RoutineExercise> _exercises;

  bool _missingExercises = false;

  @override
  void initState() {
    super.initState();

    final routine = widget.routine;

    _name = TextEditingController(
      text: routine?.name ?? '',
    );

    _notes = TextEditingController(
      text: routine?.notes ?? '',
    );

    _exercises = [
      ...?routine?.exercises,
    ];
  }

  Future<void> _editExercise({
    int? index,
  }) async {
    if (index == null &&
        _exercises.length >= 50) {
      return;
    }

    final exercise = index == null
        ? null
        : _exercises[index];

    final result = await showDialog<RoutineExercise>(
      context: context,
      builder: (_) => _ExerciseEditor(
        exercise: exercise,
      ),
    );

    if (!mounted || result == null) return;

    setState(() {
      if (index == null) {
        _exercises.add(result);
      } else {
        _exercises[index] = result;
      }

      _missingExercises = false;
    });
  }

  void _move(int index, int direction) {
    final target = index + direction;

    if (target < 0 ||
        target >= _exercises.length) {
      return;
    }

    setState(() {
      final exercise =
      _exercises.removeAt(index);

      _exercises.insert(
        target,
        exercise,
      );
    });
  }

  void _finish() {
    final valid = _form.currentState!.validate();

    if (_exercises.isEmpty) {
      setState(() {
        _missingExercises = true;
      });
    }

    if (!valid || _exercises.isEmpty) {
      return;
    }

    Navigator.pop(
      context,
      PersonalRoutine(
        id: widget.id,
        name: _name.text,
        notes: _notes.text,
        exercises: _exercises,
      ),
    );
  }

  Widget _exerciseCard(int index) {
    final exercise = _exercises[index];

    final scheme =
        Theme.of(context).colorScheme;

    return Container(
      margin: const EdgeInsets.only(
        bottom: 9,
      ),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: scheme.primary.withValues(
          alpha: 0.06,
        ),
        borderRadius:
        BorderRadius.circular(15),
      ),
      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Text(
            '${index + 1}. ${exercise.name}',
            style: const TextStyle(
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 7),

          Text(
            '${exercise.sets} series × '
                '${exercise.repetitions} repeticiones',
          ),

          const SizedBox(height: 4),

          Text(
            'Descanso: ${exercise.restSeconds} s',
          ),

          Wrap(
            children: [
              IconButton(
                tooltip: 'Mover arriba',
                onPressed: index == 0
                    ? null
                    : () => _move(index, -1),
                icon: const Icon(
                  Icons.arrow_upward_rounded,
                ),
              ),

              IconButton(
                tooltip: 'Mover abajo',
                onPressed:
                index == _exercises.length - 1
                    ? null
                    : () => _move(index, 1),
                icon: const Icon(
                  Icons.arrow_downward_rounded,
                ),
              ),

              IconButton(
                tooltip: 'Editar ejercicio',
                onPressed: () => _editExercise(
                  index: index,
                ),
                icon: const Icon(
                  Icons.edit_outlined,
                ),
              ),

              IconButton(
                tooltip: 'Retirar ejercicio',
                onPressed: () {
                  setState(() {
                    _exercises.removeAt(index);
                  });
                },
                icon: Icon(
                  Icons.delete_outline_rounded,
                  color: scheme.error,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme =
        Theme.of(context).colorScheme;

    return AlertDialog(
      title: Text(
        widget.routine == null
            ? 'Nueva rutina'
            : 'Editar rutina',
      ),
      scrollable: true,
      content: SizedBox(
        width: 420,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment:
            CrossAxisAlignment.start,
            children: [
              TextFormField(
                controller: _name,
                maxLength: 80,
                textCapitalization:
                TextCapitalization.sentences,
                decoration: const InputDecoration(
                  labelText: 'Nombre de la rutina',
                  prefixIcon: Icon(
                    Icons.fitness_center_rounded,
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

              const SizedBox(height: 12),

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

              const SizedBox(height: 18),

              Text(
                'Ejercicios (${_exercises.length})',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                ),
              ),

              const SizedBox(height: 12),

              if (_exercises.isEmpty)
                const Text(
                  'Todavía no has añadido ejercicios.',
                ),

              for (var i = 0;
              i < _exercises.length;
              i++)
                _exerciseCard(i),

              if (_missingExercises)
                Padding(
                  padding: const EdgeInsets.only(
                    top: 10,
                    bottom: 10,
                  ),
                  child: Text(
                    'Añade al menos un ejercicio.',
                    style: TextStyle(
                      color: scheme.error,
                    ),
                  ),
                ),

              const SizedBox(height: 12),

              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: _exercises.length >= 50
                      ? null
                      : () => _editExercise(),
                  icon: const Icon(
                    Icons.add_rounded,
                  ),
                  label: const Text(
                    'Añadir ejercicio',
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
          child: const Text('Guardar rutina'),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _notes.dispose();

    super.dispose();
  }
}

// ==================================================
// EDITOR INDIVIDUAL DE EJERCICIOS
// ==================================================

class _ExerciseEditor extends StatefulWidget {
  final RoutineExercise? exercise;

  const _ExerciseEditor({
    required this.exercise,
  });

  @override
  State<_ExerciseEditor> createState() =>
      _ExerciseEditorState();
}

class _ExerciseEditorState
    extends State<_ExerciseEditor> {
  final _form = GlobalKey<FormState>();

  late final TextEditingController _name;
  late final TextEditingController _sets;
  late final TextEditingController _reps;
  late final TextEditingController _rest;

  @override
  void initState() {
    super.initState();

    final exercise = widget.exercise;

    _name = TextEditingController(
      text: exercise?.name ?? '',
    );

    _sets = TextEditingController(
      text: exercise?.sets.toString() ?? '',
    );

    _reps = TextEditingController(
      text:
      exercise?.repetitions.toString() ?? '',
    );

    _rest = TextEditingController(
      text: exercise?.restSeconds.toString() ?? '',
    );
  }

  Widget _numberField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    required int minimum,
    required int maximum,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
      ),
      validator: (value) {
        final number = int.tryParse(
          value?.trim() ?? '',
        );

        if (number == null ||
            number < minimum ||
            number > maximum) {
          return 'Introduce un número entre '
              '$minimum y $maximum.';
        }

        return null;
      },
    );
  }

  void _finish() {
    if (!_form.currentState!.validate()) {
      return;
    }

    Navigator.pop(
      context,
      RoutineExercise(
        name: _name.text,
        sets: int.parse(_sets.text.trim()),
        repetitions: int.parse(
          _reps.text.trim(),
        ),
        restSeconds: int.parse(
          _rest.text.trim(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.exercise == null
            ? 'Añadir ejercicio'
            : 'Editar ejercicio',
      ),
      scrollable: true,
      content: SizedBox(
        width: 380,
        child: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextFormField(
                controller: _name,
                maxLength: 80,
                decoration: const InputDecoration(
                  labelText: 'Nombre del ejercicio',
                  prefixIcon: Icon(
                    Icons.fitness_center_rounded,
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

              const SizedBox(height: 12),

              _numberField(
                controller: _sets,
                label: 'Series',
                icon: Icons.layers_outlined,
                minimum: 1,
                maximum: 100,
              ),

              const SizedBox(height: 14),

              _numberField(
                controller: _reps,
                label: 'Repeticiones por serie',
                icon: Icons.repeat_rounded,
                minimum: 1,
                maximum: 1000,
              ),

              const SizedBox(height: 14),

              _numberField(
                controller: _rest,
                label: 'Descanso en segundos',
                icon: Icons.timer_outlined,
                minimum: 0,
                maximum: 3600,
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
          child: const Text('Guardar ejercicio'),
        ),
      ],
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _sets.dispose();
    _reps.dispose();
    _rest.dispose();

    super.dispose();
  }
}