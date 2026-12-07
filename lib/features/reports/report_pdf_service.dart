import 'dart:typed_data';

import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

import '../outdoor/outdoor_models.dart';

import 'report_models.dart';

// ==================================================
// INDICADORES COMPARTIDOS
// ==================================================

class ReportMetric {
  final String title;
  final String unit;

  final double? current;
  final double? previous;

  final int decimals;

  const ReportMetric({
    required this.title,
    required this.unit,
    required this.current,
    required this.previous,
    this.decimals = 1,
  });

  String format(double? value) {
    if (value == null) {
      return 'Sin datos';
    }

    final number = reportNumber(
      value,
      decimals: decimals,
    );

    return unit.isEmpty
        ? number
        : '$number $unit';
  }

  String get currentLabel => format(current);

  String get previousLabel => format(previous);

  double? get change =>
      reportPercentChange(current, previous);
}

double? _sumOrNull(
    ReportSummary summary,
    ReportKind kind,
    ) {
  if (summary.count(kind) == 0) {
    return null;
  }

  return summary.total(kind);
}

List<ReportMetric> reportMetrics(
    ReportResult result,
    List<OutdoorSession>? outdoor,
    ) {
  final current = result.current;

  final previous = result.previous;

  final outdoorNow = outdoor == null
      ? null
      : ReportOutdoorSummary.forPeriod(
    result.period,
    outdoor,
  );

  final outdoorBefore = outdoor == null
      ? null
      : ReportOutdoorSummary.forPeriod(
    result.period.previous,
    outdoor,
  );

  return [
    ReportMetric(
      title: 'Agua registrada',
      unit: 'L',
      current:
      _sumOrNull(current, ReportKind.water) ==
          null
          ? null
          : current.waterLiters,
      previous:
      _sumOrNull(previous, ReportKind.water) ==
          null
          ? null
          : previous.waterLiters,
      decimals: 2,
    ),

    ReportMetric(
      title: 'Pasos registrados',
      unit: '',
      current:
      _sumOrNull(current, ReportKind.steps),
      previous:
      _sumOrNull(previous, ReportKind.steps),
      decimals: 0,
    ),

    ReportMetric(
      title: 'Entrenamiento registrado',
      unit: 'min',
      current:
      _sumOrNull(current, ReportKind.workout),
      previous:
      _sumOrNull(previous, ReportKind.workout),
      decimals: 0,
    ),

    ReportMetric(
      title: 'Descanso medio registrado',
      unit: 'h',
      current: current.sleepAverage,
      previous: previous.sleepAverage,
    ),

    ReportMetric(
      title: 'Registros de alimentación',
      unit: '',
      current:
      current.nutritionRecords.toDouble(),
      previous:
      previous.nutritionRecords.toDouble(),
      decimals: 0,
    ),

    ReportMetric(
      title: 'Registros de hábitos',
      unit: '',
      current:
      current.habitRecords.toDouble(),
      previous:
      previous.habitRecords.toDouble(),
      decimals: 0,
    ),

    ReportMetric(
      title: 'Distancia Outdoor guardada',
      unit: 'km',
      current: outdoorNow?.kilometers,
      previous: outdoorBefore?.kilometers,
      decimals: 2,
    ),

    ReportMetric(
      title: 'Tiempo Outdoor guardado',
      unit: 'min',
      current: outdoorNow == null
          ? null
          : outdoorNow.activeSeconds / 60,
      previous: outdoorBefore == null
          ? null
          : outdoorBefore.activeSeconds / 60,
    ),

    ReportMetric(
      title: 'Actividades Outdoor guardadas',
      unit: '',
      current:
      outdoorNow?.sessions.toDouble(),
      previous:
      outdoorBefore?.sessions.toDouble(),
      decimals: 0,
    ),
  ];
}

// ==================================================
// GENERADOR DE DOCUMENTOS PDF
// ==================================================

class ReportPdfService {
  static const _purple =
  PdfColor.fromInt(0xFF7955D9);

  static const _lightPurple =
  PdfColor.fromInt(0xFFF0EBFC);

  static const _ink =
  PdfColor.fromInt(0xFF23243E);

  static const _muted =
  PdfColor.fromInt(0xFF66677D);

  static pw.Widget _heading(String title) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(
        top: 18,
        bottom: 9,
      ),
      child: pw.Text(
        title,
        style: pw.TextStyle(
          fontSize: 14,
          color: _purple,
          fontWeight: pw.FontWeight.bold,
        ),
      ),
    );
  }

  static pw.Widget _cell(
      String value, {
        bool header = false,
      }) {
    return pw.Container(
      color: header ? _lightPurple : null,
      padding: const pw.EdgeInsets.all(7),
      child: pw.Text(
        value,
        style: pw.TextStyle(
          color: _ink,
          fontSize: 9,
          fontWeight: header
              ? pw.FontWeight.bold
              : pw.FontWeight.normal,
        ),
      ),
    );
  }

  static pw.TableRow _row(
      List<String> values, {
        bool header = false,
      }) {
    return pw.TableRow(
      repeat: header,
      children: [
        for (final value in values)
          _cell(value, header: header),
      ],
    );
  }

  static String _dailyValue(
      ReportDay day,
      ReportKind kind, {
        int decimals = 0,
      }) {
    if (!day.has(kind)) {
      return '-';
    }

    return reportNumber(
      day.total(kind),
      decimals: decimals,
    );
  }

  // ================================================
  // GENERAR PDF SIN SERVICIOS EXTERNOS
  // ================================================

  static Future<Uint8List> generate({
    required ReportResult result,
    required List<OutdoorSession>? outdoor,
  }) async {
    final document = pw.Document();

    final summary = result.current;

    final metrics = reportMetrics(
      result,
      outdoor,
    );

    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,

        margin: const pw.EdgeInsets.all(34),

        theme: pw.ThemeData.withFont(
          base: pw.Font.helvetica(),
          bold: pw.Font.helveticaBold(),
        ),

        header: (context) => pw.Column(
          crossAxisAlignment:
          pw.CrossAxisAlignment.start,
          children: [
            pw.Text(
              'MobileFitness',
              style: pw.TextStyle(
                fontSize: 20,
                color: _purple,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.SizedBox(height: 4),
            pw.Text(
              'INSIGHTS | INFORME PRIVADO',
              style: const pw.TextStyle(
                fontSize: 9,
                color: _muted,
              ),
            ),
            pw.Divider(),
          ],
        ),

        footer: (context) => pw.Column(
          children: [
            pw.Divider(),
            pw.Row(
              mainAxisAlignment:
              pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Text(
                  'MobileFitness - Uso personal',
                  style: const pw.TextStyle(
                    fontSize: 8,
                    color: _muted,
                  ),
                ),
                pw.Text(
                  'Página ${context.pageNumber} '
                      'de ${context.pagesCount}',
                  style: const pw.TextStyle(
                    fontSize: 8,
                    color: _muted,
                  ),
                ),
              ],
            ),
          ],
        ),

        build: (context) => [
          pw.SizedBox(height: 15),

          pw.Text(
            'Resumen de bienestar',
            style: pw.TextStyle(
              color: _ink,
              fontSize: 25,
              fontWeight: pw.FontWeight.bold,
            ),
          ),

          pw.SizedBox(height: 10),

          pw.Text(
            'Periodo: ${result.period.label}',
          ),

          pw.SizedBox(height: 5),

          pw.Text(
            'Periodo anterior: '
                '${result.period.previous.label}',
          ),

          pw.SizedBox(height: 14),

          pw.Container(
            padding: const pw.EdgeInsets.all(12),
            color: _lightPurple,
            child: pw.Column(
              crossAxisAlignment:
              pw.CrossAxisAlignment.start,
              children: [
                pw.Text(
                  result.sourceLabel,
                  style: pw.TextStyle(
                    color: _purple,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),

                pw.SizedBox(height: 6),

                pw.Text(
                  'Días con registros disponibles: '
                      '${summary.recordedDays} '
                      'de ${result.period.length}.',
                ),

                if (result.mayBeIncomplete) ...[
                  pw.SizedBox(height: 6),
                  pw.Text(
                    'La información puede estar '
                        'incompleta o pendiente de '
                        'sincronización.',
                  ),
                ],

                if (result.invalidRecords > 0)
                  pw.Text(
                    'Registros no interpretados: '
                        '${result.invalidRecords}.',
                  ),

                if (outdoor == null)
                  pw.Text(
                    'El historial Outdoor no '
                        'estaba disponible.',
                  ),
              ],
            ),
          ),

          _heading('Comparación de períodos'),

          pw.Table(
            border: pw.TableBorder.all(
              color: PdfColors.grey300,
              width: 0.5,
            ),
            columnWidths: {
              0: const pw.FlexColumnWidth(2.5),
              1: const pw.FlexColumnWidth(1.3),
              2: const pw.FlexColumnWidth(1.3),
            },
            children: [
              _row(
                [
                  'Indicador',
                  'Actual',
                  'Anterior',
                ],
                header: true,
              ),

              for (final metric in metrics)
                _row([
                  metric.title,
                  metric.currentLabel,
                  metric.previousLabel,
                ]),
            ],
          ),

          _heading('Detalle diario'),

          pw.Table(
            border: pw.TableBorder.all(
              color: PdfColors.grey300,
              width: 0.5,
            ),
            children: [
              _row(
                [
                  'Fecha',
                  'Agua ml',
                  'Pasos',
                  'Ejercicio min',
                  'Sueño h',
                ],
                header: true,
              ),

              for (final day in summary.days)
                _row([
                  reportDateLabel(day.date),

                  _dailyValue(
                    day,
                    ReportKind.water,
                  ),

                  _dailyValue(
                    day,
                    ReportKind.steps,
                  ),

                  _dailyValue(
                    day,
                    ReportKind.workout,
                  ),

                  _dailyValue(
                    day,
                    ReportKind.sleep,
                    decimals: 1,
                  ),
                ]),
            ],
          ),

          _heading('Interpretación del informe'),

          pw.Text(
            'Los valores corresponden a los '
                'registros disponibles. Un guion indica '
                'que no se encontró información para '
                'ese indicador durante el día.',
            style: const pw.TextStyle(
              fontSize: 10,
              lineSpacing: 3,
            ),
          ),

          pw.SizedBox(height: 8),

          pw.Text(
            'El descanso medio utiliza únicamente '
                'los días con registros de sueño. '
                'Los pasos representan la suma de '
                'los registros, no una medición '
                'independiente de pasos únicos.',
            style: const pw.TextStyle(
              fontSize: 10,
              lineSpacing: 3,
            ),
          ),

          pw.SizedBox(height: 8),

          pw.Text(
            'Outdoor utiliza las actividades '
                'conservadas en este dispositivo. '
                'Sus minutos no se suman a los '
                'entrenamientos de Firebase para '
                'evitar duplicaciones.',
            style: const pw.TextStyle(
              fontSize: 10,
              lineSpacing: 3,
            ),
          ),

          pw.SizedBox(height: 8),

          pw.Text(
            'Este documento no contiene '
                'coordenadas GPS, notas privadas, '
                'diagnósticos ni datos de identidad.',
            style: const pw.TextStyle(
              fontSize: 10,
              lineSpacing: 3,
            ),
          ),

          pw.SizedBox(height: 8),

          pw.Text(
            'No sustituye una valoración '
                'de un profesional de la salud.',
            style: pw.TextStyle(
              fontSize: 10,
              fontWeight: pw.FontWeight.bold,
              color: _purple,
            ),
          ),
        ],
      ),
    );

    return document.save();
  }
}