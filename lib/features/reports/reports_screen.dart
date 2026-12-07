import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:printing/printing.dart';

import '../outdoor/outdoor_models.dart';

import 'report_models.dart';
import 'report_repository.dart';
import 'report_pdf_service.dart';

// ==================================================
// MOBILEFITNESS INSIGHTS
// PANTALLA PRINCIPAL
// ==================================================

class ReportsScreen extends StatefulWidget {
  final WidgetBuilder? legacyBuilder;

  const ReportsScreen({
    super.key,
    this.legacyBuilder,
  });

  @override
  State<ReportsScreen> createState() =>
      _ReportsScreenState();
}

class _ReportsScreenState
    extends State<ReportsScreen> {
  final _auth = FirebaseAuth.instance;

  late final String? _uid;

  ReportRepository? _repository;

  StreamSubscription<User?>? _authSubscription;

  ReportPeriod _period =
  ReportPeriod.lastDays(7);

  Stream<ReportResult>? _reportStream;

  Future<List<OutdoorSession>>? _outdoorFuture;

  ReportKind _chartKind = ReportKind.steps;

  String _selection = '7';

  int _revision = 0;

  bool _cacheOnly = false;
  bool _busy = false;
  bool _invalidSession = false;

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

    if (uid != null && _authorized) {
      _repository = ReportRepository(uid: uid);

      _prepareSources();
    }

    _authSubscription =
        _auth.userChanges().listen((user) {
          if (!mounted) return;

          if (user?.uid != _uid ||
              user?.emailVerified != true) {
            setState(() {
              _invalidSession = true;
              _reportStream = null;
              _outdoorFuture = null;
              _repository = null;
            });
          }
        });
  }

  void _prepareSources() {
    final repository = _repository;

    if (!_authorized || repository == null) {
      return;
    }

    _reportStream = repository.watch(
      _period,
      cacheOnly: _cacheOnly,
    );

    final outdoor = repository.loadOutdoor();

    unawaited(
      outdoor.then<void>(
        (_) {},
        onError: (Object error, StackTrace stack) {},
      ),
    );

    _outdoorFuture = outdoor;

    _revision++;
  }

  void _reload() {
    if (!_authorized || _busy) return;

    setState(_prepareSources);
  }

  void _message(String message) {
    if (!mounted || !_authorized) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  // ================================================
  // PERIODOS
  // ================================================

  void _selectDays(int days) {
    if (_busy) return;

    setState(() {
      _selection = '$days';
      _period = ReportPeriod.lastDays(days);

      _prepareSources();
    });
  }

  Future<void> _pickPeriod() async {
    if (_busy || !_authorized) return;

    final now = reportDate(DateTime.now());

    final result = await showDateRangePicker(
      context: context,

      firstDate: DateTime(2000),

      lastDate: now,

      initialDateRange: DateTimeRange(
        start: _period.start,
        end: _period.end,
      ),

      helpText: 'Selecciona el perÃ­odo',
    );

    if (!mounted ||
        !_authorized ||
        result == null) {
      return;
    }

    try {
      final period = ReportPeriod(
        start: result.start,
        end: result.end,
      );

      setState(() {
        _selection = 'custom';
        _period = period;

        _prepareSources();
      });
    } catch (_) {
      _message(
        'Selecciona un perÃ­odo de mÃ¡ximo 31 dÃ­as.',
      );
    }
  }

  // ================================================
  // CONSULTA LOCAL
  // ================================================

  void _changeCacheMode(bool value) {
    if (_busy || !_authorized) return;

    setState(() {
      _cacheOnly = value;

      _prepareSources();
    });
  }

  // ================================================
  // COMPROBAR SINCRONIZACION
  // ================================================

  Future<void> _synchronize() async {
    final repository = _repository;

    if (_busy ||
        !_authorized ||
        repository == null) {
      return;
    }

    setState(() {
      _busy = true;
    });

    try {
      await repository.waitForPendingWrites();

      final result = await repository.fetchServer(
        _period,
      );

      if (!mounted || !_authorized) return;

      setState(() {
        _cacheOnly = false;

        _prepareSources();
      });

      _message(
        result.pendingWrites
            ? 'TodavÃ­a existen cambios pendientes.'
            : result.fromCache
            ? 'No se confirmÃ³ la consulta '
            'desde el servidor.'
            : 'Consulta confirmada por Firestore.',
      );
    } catch (_) {
      _message(
        'No se pudo confirmar la sincronizaciÃ³n. '
            'Puedes seguir consultando los datos locales.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  // ================================================
  // EXPORTACION DE INFORMES
  // ================================================

  Future<void> _export(
      ReportResult result,
      List<OutdoorSession>? outdoor,
      ) async {
    if (_busy || !_authorized) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text(
          'Compartir informe privado',
        ),

        content: Text(
          'El PDF contendrÃ¡ tus registros '
              'personales de bienestar.\n\n'
              '${result.sourceLabel}.\n\n'
              'Las aplicaciones con las que compartas '
              'el documento podrÃ¡n conservar una copia.'
              '${result.mayBeIncomplete
              ? '\n\nLos datos podrÃ­an estar incompletos.'
              : ''}',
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
            child: const Text('Generar PDF'),
          ),
        ],
      ),
    );

    if (!mounted ||
        !_authorized ||
        confirmed != true ||
        _busy) {
      return;
    }

    setState(() {
      _busy = true;
    });

    try {
      final bytes = await ReportPdfService.generate(
        result: result,
        outdoor: outdoor,
      );

      if (!mounted || !_authorized) return;

      await Printing.sharePdf(
        bytes: bytes,
        filename:
        'MobileFitness_'
            '${result.period.firstKey}_'
            '${result.period.lastKey}.pdf',
      );
    } catch (_) {
      _message(
        'No se pudo generar o compartir el informe.',
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  // ================================================
  // ESTADISTICAS ANTERIORES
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
      _reload();
    }
  }

  // ================================================
  // ENCABEZADO VISUAL
  // ================================================

  Widget _hero() {
    return Container(
      padding: const EdgeInsets.all(20),

      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(25),

        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFF7955D9),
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
                  'MOBILEFITNESS INSIGHTS',
                  style: TextStyle(
                    color: Colors.white70,
                    fontWeight: FontWeight.w800,
                    fontSize: 10,
                    letterSpacing: 1,
                  ),
                ),

                SizedBox(height: 12),

                Text(
                  'Cada avance cuenta.',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 28,
                    height: 1.1,
                    fontWeight: FontWeight.w800,
                  ),
                ),

                SizedBox(height: 10),

                Text(
                  'Conoce tus hÃ¡bitos y observa '
                      'tu progreso personal.',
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
            width: 68,
            height: 68,
            decoration: BoxDecoration(
              color: Colors.white.withValues(
                alpha: 0.15,
              ),
              borderRadius:
              BorderRadius.circular(22),
            ),
            child: const Icon(
              Icons.insights_rounded,
              size: 43,
              color: Colors.white,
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
          style: const TextStyle(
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
  // SELECTOR DE PERIODOS
  // ================================================

  Widget _periodSelector() {
    return Card(
      margin: EdgeInsets.zero,

      child: Padding(
        padding: const EdgeInsets.all(15),

        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            _section('PerÃ­odo del informe'),

            const SizedBox(height: 12),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('7 dÃ­as'),
                  selected: _selection == '7',
                  onSelected: _busy
                      ? null
                      : (_) => _selectDays(7),
                ),

                ChoiceChip(
                  label: const Text('30 dÃ­as'),
                  selected: _selection == '30',
                  onSelected: _busy
                      ? null
                      : (_) => _selectDays(30),
                ),

                ChoiceChip(
                  label: const Text('Personalizado'),
                  selected: _selection == 'custom',
                  onSelected: _busy
                      ? null
                      : (_) => _pickPeriod(),
                ),
              ],
            ),

            const SizedBox(height: 13),

            Text(
              _period.label,
              style: TextStyle(
                color: _accent,
                fontWeight: FontWeight.w800,
              ),
            ),

            const SizedBox(height: 5),

            Text(
              'Comparado con: '
                  '${_period.previous.label}',
              style: TextStyle(
                color: _muted,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ================================================
  // INFORMACION DE SINCRONIZACION
  // ================================================

  Widget _syncStatus(ReportResult result) {
    final color = result.pendingWrites
        ? const Color(0xFFD3A348)
        : result.fromCache
        ? const Color(0xFF8071BC)
        : const Color(0xFF328A68);

    final icon = result.pendingWrites
        ? Icons.sync_rounded
        : result.fromCache
        ? Icons.cloud_off_rounded
        : Icons.cloud_done_outlined;

    return Container(
      padding: const EdgeInsets.all(16),

      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius:
        BorderRadius.circular(19),
      ),

      child: Row(
        crossAxisAlignment:
        CrossAxisAlignment.start,
        children: [
          Icon(
            icon,
            size: 28,
            color: color,
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment:
              CrossAxisAlignment.start,
              children: [
                Text(
                  result.sourceLabel,
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                  ),
                ),

                const SizedBox(height: 6),

                Text(
                  result.mayBeIncomplete
                      ? 'La informaciÃ³n puede estar '
                      'incompleta o desactualizada.'
                      : 'Los registros de esta consulta '
                      'fueron confirmados por Firestore.',
                  style: TextStyle(
                    color: _muted,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),

                if (result.invalidRecords > 0) ...[
                  const SizedBox(height: 6),

                  Text(
                    '${result.invalidRecords} '
                        'registros no pudieron interpretarse.',
                    style: TextStyle(
                      color: _muted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ================================================
  // CONFIGURACION DEL MODO LOCAL
  // ================================================

  Widget _offlineControls() {
    return Card(
      margin: EdgeInsets.zero,

      child: Padding(
        padding: const EdgeInsets.all(12),

        child: Column(
          children: [
            SwitchListTile(
              contentPadding: EdgeInsets.zero,

              secondary: Icon(
                Icons.storage_rounded,
                color: _accent,
              ),

              title: const Text(
                'Consultar solo datos locales',
              ),

              subtitle: const Text(
                'No solicita nuevos datos al servidor '
                    'desde este informe.',
              ),

              value: _cacheOnly,

              onChanged: _busy
                  ? null
                  : _changeCacheMode,
            ),

            const Divider(),

            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : _synchronize,

                icon: const Icon(
                  Icons.sync_rounded,
                ),

                label: const Text(
                  'Comprobar sincronizaciÃ³n',
                ),
              ),
            ),

            const SizedBox(height: 5),

            SizedBox(
              width: double.infinity,
              child: TextButton.icon(
                onPressed: _busy
                    ? null
                    : _reload,

                icon: const Icon(
                  Icons.refresh_rounded,
                ),

                label: const Text(
                  'Actualizar informe',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ================================================
  // INDICADORES
  // ================================================

  static const _metricIcons = [
    Icons.water_drop_rounded,
    Icons.directions_walk_rounded,
    Icons.fitness_center_rounded,
    Icons.bedtime_rounded,
    Icons.restaurant_rounded,
    Icons.checklist_rounded,
    Icons.route_rounded,
    Icons.timer_outlined,
    Icons.directions_bike_rounded,
  ];

  static const _metricColors = [
    Color(0xFF3980CF),
    Color(0xFFC18A42),
    Color(0xFF7955D9),
    Color(0xFF8071BC),
    Color(0xFF328A68),
    Color(0xFF39978C),
    Color(0xFF328A78),
    Color(0xFF3980CF),
    Color(0xFF328A78),
  ];

  Widget _metricCard(
      ReportMetric metric,
      int index,
      bool comparable,
      ) {
    final color = _metricColors[index];

    final change = comparable
        ? metric.change
        : null;

    return Container(
      padding: const EdgeInsets.all(15),

      decoration: BoxDecoration(
        color: _surface,
        borderRadius:
        BorderRadius.circular(20),
      ),

      child: Column(
        crossAxisAlignment:
        CrossAxisAlignment.start,

        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: color.withValues(alpha: 0.13),
              borderRadius:
              BorderRadius.circular(13),
            ),
            child: Icon(
              _metricIcons[index],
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

          const SizedBox(height: 10),

          Text(
            metric.currentLabel,
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            metric.title,
            style: TextStyle(
              color: _muted,
              fontSize: 12,
            ),
          ),

          const SizedBox(height: 9),

          Text(
            'Anterior: ${metric.previousLabel}',
            style: TextStyle(
              color: _muted,
              fontSize: 11,
            ),
          ),

          if (change != null) ...[
            const SizedBox(height: 6),

            Text(
              '${change > 0 ? '+' : ''}'
                  '${reportNumber(change)} %',
              style: TextStyle(
                color: _accent,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _metrics(
      ReportResult result,
      List<OutdoorSession>? outdoor,
      ) {
    final metrics = reportMetrics(
      result,
      outdoor,
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        final largeText =
            MediaQuery.textScalerOf(context)
                .scale(16) > 21;

        final columns = largeText ||
            constraints.maxWidth < 280
            ? 1
            : 2;

        final width = (
            constraints.maxWidth -
                (columns - 1) * 10
        ) / columns;

        return Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            for (var i = 0;
            i < metrics.length;
            i++)
              SizedBox(
                width: width,
                child: _metricCard(
                  metrics[i],
                  i,
                  !result.mayBeIncomplete,
                ),
              ),
          ],
        );
      },
    );
  }

  // ================================================
  // GRAFICOS POR DIA
  // ================================================

  Widget _chart(ReportSummary summary) {
    final days = summary.days;

    final maximum = days.fold<double>(
      0,
          (value, day) => math.max(
        value,
        day.total(_chartKind),
      ),
    );

    final chartColor =
    _chartKind == ReportKind.water
        ? const Color(0xFF3980CF)
        : _accent;

    return Card(
      margin: EdgeInsets.zero,

      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            _section('EvoluciÃ³n diaria'),

            const SizedBox(height: 12),

            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                for (final kind in [
                  ReportKind.steps,
                  ReportKind.water,
                  ReportKind.sleep,
                  ReportKind.workout,
                ])
                  ChoiceChip(
                    label: Text(kind.label),

                    selected: _chartKind == kind,

                    onSelected: (_) {
                      setState(() {
                        _chartKind = kind;
                      });
                    },
                  ),
              ],
            ),

            const SizedBox(height: 16),

            Text(
              switch (_chartKind) {
                ReportKind.water =>
                'Agua registrada en mililitros',
                ReportKind.steps =>
                'Pasos registrados',
                ReportKind.sleep =>
                'Horas de descanso registradas',
                ReportKind.workout =>
                'Minutos de entrenamiento',
                _ => 'Registros diarios',
              },
              style: TextStyle(
                color: _muted,
                fontSize: 12,
              ),
            ),

            const SizedBox(height: 18),

            if (summary.count(_chartKind) == 0)
              const Padding(
                padding: EdgeInsets.all(20),
                child: Center(
                  child: Text(
                    'No hay registros disponibles '
                        'para este indicador.',
                    textAlign: TextAlign.center,
                  ),
                ),
              )
            else
              LayoutBuilder(
                builder: (context, constraints) {
                  final width = math.max(
                    constraints.maxWidth,
                    days.length * 46.0,
                  );

                  return SingleChildScrollView(
                    scrollDirection: Axis.horizontal,

                    child: SizedBox(
                      width: width,
                      height: 175,

                      child: Row(
                        crossAxisAlignment:
                        CrossAxisAlignment.end,

                        children: [
                          for (final day in days)
                            Expanded(
                              child: _bar(
                                day,
                                maximum,
                                chartColor,
                              ),
                            ),
                        ],
                      ),
                    ),
                  );
                },
              ),

            const SizedBox(height: 10),

            Text(
              'Un guion representa ausencia '
                  'de registros. Desliza horizontalmente '
                  'para consultar perÃ­odos largos.',
              style: TextStyle(
                color: _muted,
                fontSize: 11,
                height: 1.4,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _bar(
      ReportDay day,
      double maximum,
      Color color,
      ) {
    final hasData = day.has(_chartKind);

    final value = day.total(_chartKind);

    final fraction = maximum <= 0
        ? 0.0
        : (value / maximum)
        .clamp(0.0, 1.0)
        .toDouble();

    final label = hasData
        ? reportNumber(
      value,
      decimals:
      _chartKind == ReportKind.sleep
          ? 1
          : 0,
    )
        : '-';

    return Semantics(
      label:
      '${reportDateLabel(day.date)}: $label',

      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 3,
        ),

        child: Column(
          children: [
            SizedBox(
              height: 23,

              child: FittedBox(
                fit: BoxFit.scaleDown,

                child: Text(
                  label,
                  style: TextStyle(
                    color: _muted,
                    fontSize: 10,
                  ),
                ),
              ),
            ),

            Expanded(
              child: Container(
                alignment: Alignment.bottomCenter,

                decoration: BoxDecoration(
                  color: color.withValues(
                    alpha: 0.07,
                  ),
                  borderRadius:
                  BorderRadius.circular(8),
                ),

                child: FractionallySizedBox(
                  heightFactor: fraction,
                  widthFactor: 0.72,

                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius:
                      BorderRadius.circular(7),
                    ),
                  ),
                ),
              ),
            ),

            const SizedBox(height: 8),

            Text(
              '${day.date.day}/${day.date.month}',
              style: TextStyle(
                color: _muted,
                fontSize: 10,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ================================================
  // RESUMEN DE COBERTURA
  // ================================================

  Widget _coverage(ReportResult result) {
    final summary = result.current;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),

        child: Column(
          crossAxisAlignment:
          CrossAxisAlignment.start,
          children: [
            _section(
              'InformaciÃ³n disponible',
              subtitle:
              'No todos los dÃ­as necesitan '
                  'tener registros.',
            ),

            const SizedBox(height: 15),

            Text(
              '${summary.recordedDays} de '
                  '${result.period.length} dÃ­as '
                  'con registros disponibles',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
              ),
            ),

            const SizedBox(height: 10),

            LinearProgressIndicator(
              value: summary.recordedDays /
                  result.period.length,
              color: _accent,
            ),

            const SizedBox(height: 16),

            for (final kind
            in ReportKind.values)
              Padding(
                padding:
                const EdgeInsets.only(bottom: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(kind.label),
                    ),
                    Text(
                      '${summary.daysWith(kind)} dÃ­as',
                      style: TextStyle(
                        color: _muted,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ================================================
  // INFORMACION SOBRE MODO SIN CONEXION
  // ================================================

  Widget _offlineHelp() {
    return const Card(
      child: ExpansionTile(
        leading: Icon(
          Icons.wifi_off_rounded,
        ),

        title: Text(
          'Acerca del modo sin conexiÃ³n',
        ),

        childrenPadding:
        EdgeInsets.fromLTRB(16, 0, 16, 16),

        children: [
          Text(
            'El calendario personal, las recetas, '
                'las rutinas propias, la mascota y '
                'el historial Outdoor conservan '
                'sus datos en el dispositivo.\n\n'
                'Los registros de Firebase pueden '
                'consultarse desde la cachÃ© disponible. '
                'No se garantiza que contenga todo '
                'el historial.\n\n'
                'El inicio de sesiÃ³n, la recuperaciÃ³n '
                'de contraseÃ±as y las funciones '
                'sociales pueden necesitar Internet.\n\n'
                'Los datos locales de otros mÃ³dulos '
                'no se sincronizan automÃ¡ticamente '
                'entre diferentes telÃ©fonos.',
          ),
        ],
      ),
    );
  }

  // ================================================
  // CONTENIDO DEL INFORME
  // ================================================

  Widget _reportContent(ReportResult result) {
    return FutureBuilder<List<OutdoorSession>>(
      key: ValueKey('outdoor_$_revision'),

      future: _outdoorFuture,

      builder: (context, outdoorSnapshot) {
        final outdoor = outdoorSnapshot.hasError
            ? null
            : outdoorSnapshot.data;

        final outdoorLoading =
            outdoorSnapshot.connectionState ==
                ConnectionState.waiting;

        return Column(
          crossAxisAlignment:
          CrossAxisAlignment.stretch,

          children: [
            _syncStatus(result),

            const SizedBox(height: 20),

            _section(
              'Resumen del perÃ­odo',
              subtitle:
              'ComparaciÃ³n con los dÃ­as anteriores.',
            ),

            const SizedBox(height: 12),

            if (outdoorLoading)
              const LinearProgressIndicator(),

            if (outdoorSnapshot.hasError)
              const Card(
                child: ListTile(
                  leading: Icon(
                    Icons.info_outline_rounded,
                  ),
                  title: Text(
                    'Historial Outdoor no disponible',
                  ),
                  subtitle: Text(
                    'Los datos restantes se mantienen '
                        'disponibles.',
                  ),
                ),
              ),

            _metrics(result, outdoor),

            const SizedBox(height: 20),

            _chart(result.current),

            const SizedBox(height: 16),

            _coverage(result),

            const SizedBox(height: 18),

            FilledButton.icon(
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.all(16),
                backgroundColor:
                const Color(0xFF7955D9),
                foregroundColor: Colors.white,
              ),

              onPressed: _busy || outdoorLoading
                  ? null
                  : () => _export(
                result,
                outdoor,
              ),

              icon: const Icon(
                Icons.picture_as_pdf_outlined,
              ),

              label: const Text(
                'Generar y compartir informe PDF',
              ),
            ),

            const SizedBox(height: 10),

            Text(
              'El informe incluye Ãºnicamente '
                  'los datos disponibles. '
                  'Outdoor se mantiene separado '
                  'de los entrenamientos de Firebase.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: _muted,
                fontSize: 11,
                height: 1.5,
              ),
            ),
          ],
        );
      },
    );
  }

  // ================================================
  // ESTADOS DE CONSULTA
  // ================================================

  Widget _report() {
    return StreamBuilder<ReportResult>(
      key: ValueKey('report_$_revision'),

      stream: _reportStream,

      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  Icon(
                    Icons.cloud_off_rounded,
                    size: 42,
                    color: _accent,
                  ),

                  const SizedBox(height: 12),

                  const Text(
                    'No se pudo consultar el informe.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                    ),
                  ),

                  const SizedBox(height: 8),

                  const Text(
                    'Comprueba tu sesiÃ³n, los permisos '
                        'y los datos locales disponibles.',
                    textAlign: TextAlign.center,
                  ),

                  const SizedBox(height: 10),

                  OutlinedButton(
                    onPressed: _busy
                        ? null
                        : _reload,
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
            ),
          );
        }

        final result = snapshot.data;

        if (result == null) {
          return const Padding(
            padding: EdgeInsets.all(24),
            child: Center(
              child: CircularProgressIndicator(),
            ),
          );
        }

        return _reportContent(result);
      },
    );
  }

  // ================================================
  // INTERFAZ PRINCIPAL
  // ================================================

  Widget _body() {
    if (!_authorized) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),

          child: Column(
            mainAxisSize: MainAxisSize.min,

            children: [
              Icon(
                Icons.lock_outline_rounded,
                size: 48,
              ),

              SizedBox(height: 15),

              Text(
                'SesiÃ³n no disponible',
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                ),
              ),

              SizedBox(height: 8),

              Text(
                'Inicia sesiÃ³n con una cuenta verificada.',
                textAlign: TextAlign.center,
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
            color: _accent,
            minHeight: 3,
          ),

        Expanded(
          child: AbsorbPointer(
            absorbing: _busy,

            child: ListView(
              padding: const EdgeInsets.all(16),

              children: [
                _hero(),

                const SizedBox(height: 18),

                _periodSelector(),

                const SizedBox(height: 12),

                _offlineControls(),

                const SizedBox(height: 18),

                _report(),

                const SizedBox(height: 20),

                _offlineHelp(),

                if (widget.legacyBuilder != null) ...[
                  const SizedBox(height: 14),

                  OutlinedButton.icon(
                    onPressed: _openLegacy,
                    icon: const Icon(
                      Icons.bar_chart_rounded,
                    ),
                    label: const Text(
                      'Abrir estadÃ­sticas anteriores',
                    ),
                  ),
                ],

                const SizedBox(height: 18),

                Text(
                  'MobileFitness Insights es una '
                      'herramienta de organizaciÃ³n '
                      'y seguimiento personal. '
                      'No realiza diagnÃ³sticos mÃ©dicos.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _muted,
                    fontSize: 12,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,

      child: Scaffold(
        backgroundColor: _dark
            ? const Color(0xFF181827)
            : const Color(0xFFF5F4FC),

        appBar: AppBar(
          title: const Text(
            'Informes de bienestar',
          ),

          actions: [
            IconButton(
              tooltip: 'Actualizar',

              onPressed: _busy || !_authorized
                  ? null
                  : _reload,

              icon: const Icon(
                Icons.refresh_rounded,
              ),
            ),

            if (widget.legacyBuilder != null)
              IconButton(
                tooltip: 'EstadÃ­sticas anteriores',

                onPressed: _busy || !_authorized
                    ? null
                    : _openLegacy,

                icon: const Icon(
                  Icons.history_rounded,
                ),
              ),
          ],
        ),

        body: SafeArea(
          top: false,
          child: _body(),
        ),
      ),
    );
  }

  @override
  void dispose() {
    unawaited(
      _authSubscription?.cancel(),
    );

    super.dispose();
  }
}
