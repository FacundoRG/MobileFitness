import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'outdoor_models.dart';

// ==================================================
// VISUALIZACION DEL RECORRIDO GPS
// ==================================================

class OutdoorRouteArtwork extends StatelessWidget {
  final List<OutdoorPoint> points;

  const OutdoorRouteArtwork({
    super.key,
    required this.points,
  });

  @override
  Widget build(BuildContext context) {
    final dark =
        Theme.of(context).brightness ==
            Brightness.dark;

    return Column(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(23),
          child: AspectRatio(
            aspectRatio: 1.55,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CustomPaint(
                  painter: _OutdoorRoutePainter(
                    points: points,
                    dark: dark,
                  ),
                ),

                if (points.isEmpty)
                  Center(
                    child: Padding(
                      padding:
                      const EdgeInsets.all(25),
                      child: Column(
                        mainAxisSize:
                        MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.location_searching_rounded,
                            size: 42,
                            color: dark
                                ? const Color(
                              0xFF8FD3BD,
                            )
                                : const Color(
                              0xFF328A78,
                            ),
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Tu recorrido aparecerá aquí',
                            textAlign:
                            TextAlign.center,
                            style: TextStyle(
                              fontWeight:
                              FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                Positioned(
                  top: 12,
                  left: 12,
                  child: Container(
                    padding:
                    const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: dark
                          ? const Color(0xFF243B35)
                          : Colors.white,
                      borderRadius:
                      BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${points.length} puntos GPS',
                      style: TextStyle(
                        color: dark
                            ? const Color(0xFF8FD3BD)
                            : const Color(0xFF287B6E),
                        fontWeight: FontWeight.w700,
                        fontSize: 10,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 10),

        const Wrap(
          alignment: WrapAlignment.center,
          spacing: 18,
          runSpacing: 8,
          children: [
            _RouteLegend(
              color: Color(0xFF328A78),
              label: 'Inicio',
            ),
            _RouteLegend(
              color: Color(0xFFD38D55),
              label: 'Última posición',
            ),
          ],
        ),

        const SizedBox(height: 8),

        Text(
          'Trazado GPS · Sin mapa de calles',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: Theme.of(context)
                .colorScheme
                .onSurfaceVariant,
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

// ==================================================
// LEYENDA
// ==================================================

class _RouteLegend extends StatelessWidget {
  final Color color;
  final String label;

  const _RouteLegend({
    required this.color,
    required this.label,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 9,
          height: 9,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
          ),
        ),
        const SizedBox(width: 6),
        Text(
          label,
          style: const TextStyle(
            fontSize: 11,
          ),
        ),
      ],
    );
  }
}

// ==================================================
// DIBUJAR EL TRAZADO DE COORDENADAS
// ==================================================

class _OutdoorRoutePainter extends CustomPainter {
  final List<OutdoorPoint> points;

  final bool dark;

  const _OutdoorRoutePainter({
    required this.points,
    required this.dark,
  });

  // Normalizar longitud para admitir recorridos
  // que crucen el meridiano de 180 grados.

  double _longitudeDifference(
      double longitude,
      double origin,
      ) {
    return (
        (longitude - origin + 540) % 360
    ) - 180;
  }

  void _marker(
      Canvas canvas,
      Offset position,
      Color color,
      ) {
    canvas.drawCircle(
      position,
      9,
      Paint()
        ..color = Colors.white
        ..isAntiAlias = true,
    );

    canvas.drawCircle(
      position,
      6,
      Paint()
        ..color = color
        ..isAntiAlias = true,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    final background = dark
        ? const Color(0xFF1D322D)
        : const Color(0xFFE4EEE9);

    canvas.drawRect(
      Offset.zero & size,
      Paint()..color = background,
    );

    // Cuadricula decorativa.
    // No representa calles ni una escala fija.

    final gridPaint = Paint()
      ..color = (
          dark
              ? const Color(0xFF527369)
              : const Color(0xFFA7C3B7)
      ).withValues(alpha: 0.35)
      ..strokeWidth = 1;

    for (double x = 0;
    x <= size.width;
    x += 32) {
      canvas.drawLine(
        Offset(x, 0),
        Offset(x, size.height),
        gridPaint,
      );
    }

    for (double y = 0;
    y <= size.height;
    y += 32) {
      canvas.drawLine(
        Offset(0, y),
        Offset(size.width, y),
        gridPaint,
      );
    }

    if (points.isEmpty) return;

    // Convertir coordenadas geograficas en una
    // proyeccion local aproximada.

    final origin = points.first;

    final longitudeFactor = math.max(
      0.000001,
      math.cos(
        origin.latitude * math.pi / 180,
      ).abs(),
    );

    final projected = [
      for (final point in points)
        Offset(
          _longitudeDifference(
            point.longitude,
            origin.longitude,
          ) * longitudeFactor,

          -(point.latitude - origin.latitude),
        ),
    ];

    var minX = projected.first.dx;
    var maxX = projected.first.dx;
    var minY = projected.first.dy;
    var maxY = projected.first.dy;

    for (final point in projected) {
      minX = math.min(minX, point.dx);
      maxX = math.max(maxX, point.dx);
      minY = math.min(minY, point.dy);
      maxY = math.max(maxY, point.dy);
    }

    final width = math.max(
      maxX - minX,
      0.000001,
    );

    final height = math.max(
      maxY - minY,
      0.000001,
    );

    final drawingWidth =
    math.max(1.0, size.width - 56);

    final drawingHeight =
    math.max(1.0, size.height - 76);

    final scale = math.min(
      drawingWidth / width,
      drawingHeight / height,
    );

    final centerX = (minX + maxX) / 2;
    final centerY = (minY + maxY) / 2;

    final positions = [
      for (final point in projected)
        Offset(
          size.width / 2 +
              (point.dx - centerX) * scale,

          size.height / 2 + 10 +
              (point.dy - centerY) * scale,
        ),
    ];

    final route = Path()
      ..moveTo(
        positions.first.dx,
        positions.first.dy,
      );

    for (var i = 1;
    i < positions.length;
    i++) {
      final current = positions[i];

      if (points[i].segment !=
          points[i - 1].segment) {
        route.moveTo(
          current.dx,
          current.dy,
        );
      } else {
        route.lineTo(
          current.dx,
          current.dy,
        );
      }
    }

    final outline = Paint()
      ..color = dark
          ? const Color(0xFF10251F)
          : Colors.white
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    final routePaint = Paint()
      ..color = dark
          ? const Color(0xFF79D2B5)
          : const Color(0xFF328A78)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;

    canvas.drawPath(route, outline);

    canvas.drawPath(route, routePaint);

    _marker(
      canvas,
      positions.first,
      const Color(0xFF328A78),
    );

    if (positions.length > 1) {
      _marker(
        canvas,
        positions.last,
        const Color(0xFFD38D55),
      );
    }
  }

  @override
  bool shouldRepaint(
      covariant _OutdoorRoutePainter oldDelegate,
      ) {
    return oldDelegate.points != points ||
        oldDelegate.dark != dark;
  }
}