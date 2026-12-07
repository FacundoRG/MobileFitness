import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'life_models.dart';

// ==================================================
// MASCOTA ANIMADA
// ==================================================

class LifePetArtwork extends StatefulWidget {
  final LifeState life;
  final bool reduceMotion;

  const LifePetArtwork({
    super.key,
    required this.life,
    this.reduceMotion = false,
  });

  @override
  State<LifePetArtwork> createState() =>
      _LifePetArtworkState();
}

class _LifePetArtworkState
    extends State<LifePetArtwork>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  bool _happy = false;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      vsync: this,
      duration: const Duration(
        milliseconds: 2200,
      ),
      value: 0.5,
    );
  }

  void _updateMotion() {
    final reduced =
        widget.reduceMotion ||
            MediaQuery.of(context).disableAnimations;

    if (reduced) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateMotion();
  }

  @override
  void didUpdateWidget(
      covariant LifePetArtwork oldWidget,
      ) {
    super.didUpdateWidget(oldWidget);

    if (oldWidget.reduceMotion !=
        widget.reduceMotion) {
      _updateMotion();
    }
  }

  void _interact() {
    setState(() {
      _happy = !_happy;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'Saludar a ${widget.life.petName}',
      child: GestureDetector(
        onTap: _interact,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(25),
          child: AspectRatio(
            aspectRatio: 4 / 3,
            child: AnimatedBuilder(
              animation: _controller,
              builder: (context, child) {
                return CustomPaint(
                  painter: _PetPainter(
                    life: widget.life,
                    progress: _controller.value,
                    happy: _happy,
                  ),
                  child: const SizedBox.expand(),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();

    super.dispose();
  }
}

// ==================================================
// DIBUJAR HABITACION Y MASCOTA
// ==================================================

class _PetPainter extends CustomPainter {
  final LifeState life;
  final double progress;
  final bool happy;

  const _PetPainter({
    required this.life,
    required this.progress,
    required this.happy,
  });

  Paint _paint(Color color) {
    return Paint()
      ..color = color
      ..isAntiAlias = true;
  }

  void _oval(
      Canvas canvas,
      double x,
      double y,
      double width,
      double height,
      Color color,
      ) {
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(x, y),
        width: width,
        height: height,
      ),
      _paint(color),
    );
  }

  void _rounded(
      Canvas canvas,
      double x,
      double y,
      double width,
      double height,
      double radius,
      Color color,
      ) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(
          x, y, width, height,
        ),
        Radius.circular(radius),
      ),
      _paint(color),
    );
  }

  Paint _stroke(
      Color color,
      double width,
      ) {
    return Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..isAntiAlias = true;
  }

  // ================================================
  // PALETAS DE HABITACIONES
  // ================================================

  List<Color> get _roomColors {
    return switch (life.room) {
      LifeItem.garden => const [
        Color(0xFFE0F0DE),
        Color(0xFFB1D3B6),
        Color(0xFFCBDDC4),
        Color(0xFF9DBF9F),
      ],

      LifeItem.stars => const [
        Color(0xFFBFC7F0),
        Color(0xFF7F88BD),
        Color(0xFFAAADD2),
        Color(0xFF8589B5),
      ],

      _ => const [
        Color(0xFFEBE2FD),
        Color(0xFFC8B3EF),
        Color(0xFFD6C4EA),
        Color(0xFFBBA3E0),
      ],
    };
  }

  // ================================================
  // PALETAS DE MASCOTAS
  // ================================================

  List<Color> get _petColors {
    return switch (life.pet) {
      LifePet.bunny => const [
        Color(0xFFAC8BE9),
        Color(0xFFDBC7FF),
        Color(0xFFF0D7EB),
      ],

      LifePet.cat => const [
        Color(0xFFE0A06D),
        Color(0xFFFFDDB3),
        Color(0xFFF4BFA2),
      ],

      LifePet.bear => const [
        Color(0xFF73B5AF),
        Color(0xFFC8E8DA),
        Color(0xFFF1DFC8),
      ],
    };
  }

  // ================================================
  // ESTRELLAS DECORATIVAS
  // ================================================

  void _star(
      Canvas canvas,
      double x,
      double y,
      double radius,
      Color color,
      ) {
    final path = Path()
      ..moveTo(x, y - radius)
      ..lineTo(x + radius * 0.25, y - radius * 0.25)
      ..lineTo(x + radius, y)
      ..lineTo(x + radius * 0.25, y + radius * 0.25)
      ..lineTo(x, y + radius)
      ..lineTo(x - radius * 0.25, y + radius * 0.25)
      ..lineTo(x - radius, y)
      ..lineTo(x - radius * 0.25, y - radius * 0.25)
      ..close();

    canvas.drawPath(
      path,
      _paint(color),
    );
  }

  // ================================================
  // HABITACION
  // ================================================

  void _drawRoom(Canvas canvas) {
    final colors = _roomColors;

    const area = Rect.fromLTWH(
      0, 0, 320, 240,
    );

    final background = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          colors[0],
          colors[1],
        ],
      ).createShader(area);

    canvas.drawRect(area, background);

    // Ventana.

    _rounded(
      canvas,
      106, 12, 108, 105, 46,
      const Color(0xFFF5F2FC),
    );

    final window = RRect.fromRectAndRadius(
      const Rect.fromLTWH(
        113, 19, 94, 91,
      ),
      const Radius.circular(39),
    );

    canvas.save();
    canvas.clipRRect(window);

    canvas.drawRect(
      const Rect.fromLTWH(
        113, 19, 94, 91,
      ),
      _paint(
        life.room == LifeItem.stars
            ? const Color(0xFF424D86)
            : const Color(0xFFBCD8EE),
      ),
    );

    canvas.drawCircle(
      const Offset(181, 43),
      15,
      _paint(
        const Color(0xFFFFE5A5),
      ),
    );

    final mountains = Path()
      ..moveTo(113, 102)
      ..lineTo(144, 58)
      ..lineTo(168, 86)
      ..lineTo(191, 66)
      ..lineTo(207, 99)
      ..lineTo(207, 110)
      ..lineTo(113, 110)
      ..close();

    canvas.drawPath(
      mountains,
      _paint(
        life.room == LifeItem.garden
            ? const Color(0xFF86B69D)
            : const Color(0xFF98ACD7),
      ),
    );

    canvas.drawLine(
      const Offset(160, 19),
      const Offset(160, 110),
      _stroke(Colors.white70, 4),
    );

    canvas.drawLine(
      const Offset(113, 65),
      const Offset(207, 65),
      _stroke(Colors.white70, 4),
    );

    canvas.restore();

    // Piso.

    canvas.drawRect(
      const Rect.fromLTWH(
        0, 174, 320, 66,
      ),
      _paint(colors[2]),
    );

    _oval(
      canvas,
      160, 214, 210, 37,
      colors[3],
    );

    _oval(
      canvas,
      160, 214, 174, 28,
      Colors.white.withValues(alpha: 0.12),
    );

    // Maceta.

    _rounded(
      canvas,
      20, 150, 43, 35, 8,
      const Color(0xFFD7A786),
    );

    final plant = Path()
      ..moveTo(41, 150)
      ..quadraticBezierTo(7, 125, 23, 115)
      ..quadraticBezierTo(44, 119, 41, 150)
      ..quadraticBezierTo(62, 110, 69, 132)
      ..quadraticBezierTo(63, 145, 41, 150)
      ..quadraticBezierTo(24, 96, 42, 103)
      ..quadraticBezierTo(54, 124, 41, 150)
      ..close();

    canvas.drawPath(
      plant,
      _paint(
        const Color(0xFF73AC8D),
      ),
    );

    // Mueble decorativo.

    _rounded(
      canvas,
      251, 156, 49, 29, 5,
      const Color(0xFFEAD8C5),
    );

    _rounded(
      canvas,
      256, 143, 38, 14, 4,
      const Color(0xFFC8A3DE),
    );

    _rounded(
      canvas,
      259, 145, 29, 3, 1,
      Colors.white38,
    );
  }

  // ================================================
  // OREJAS DE LOS PERSONAJES
  // ================================================

  void _drawEars(Canvas canvas) {
    final colors = _petColors;

    switch (life.pet) {
      case LifePet.bunny:
        final left = Path()
          ..moveTo(123, 123)
          ..quadraticBezierTo(96, 70, 113, 76)
          ..quadraticBezierTo(146, 80, 146, 117)
          ..close();

        final right = Path()
          ..moveTo(197, 123)
          ..quadraticBezierTo(224, 70, 207, 76)
          ..quadraticBezierTo(174, 80, 174, 117)
          ..close();

        canvas.drawPath(left, _paint(colors[0]));
        canvas.drawPath(right, _paint(colors[0]));

        _oval(
          canvas,
          122, 104, 12, 29,
          colors[2],
        );

        _oval(
          canvas,
          198, 104, 12, 29,
          colors[2],
        );

        break;

      case LifePet.cat:
        final left = Path()
          ..moveTo(108, 128)
          ..lineTo(112, 84)
          ..lineTo(146, 110)
          ..close();

        final right = Path()
          ..moveTo(212, 128)
          ..lineTo(208, 84)
          ..lineTo(174, 110)
          ..close();

        canvas.drawPath(left, _paint(colors[0]));
        canvas.drawPath(right, _paint(colors[0]));

        final innerLeft = Path()
          ..moveTo(117, 115)
          ..lineTo(119, 96)
          ..lineTo(136, 110)
          ..close();

        final innerRight = Path()
          ..moveTo(203, 115)
          ..lineTo(201, 96)
          ..lineTo(184, 110)
          ..close();

        canvas.drawPath(
          innerLeft,
          _paint(colors[2]),
        );

        canvas.drawPath(
          innerRight,
          _paint(colors[2]),
        );

        break;

      case LifePet.bear:
        canvas.drawCircle(
          const Offset(116, 111),
          21,
          _paint(colors[0]),
        );

        canvas.drawCircle(
          const Offset(204, 111),
          21,
          _paint(colors[0]),
        );

        canvas.drawCircle(
          const Offset(116, 111),
          13,
          _paint(colors[2]),
        );

        canvas.drawCircle(
          const Offset(204, 111),
          13,
          _paint(colors[2]),
        );

        break;
    }
  }

  // ================================================
  // ACCESORIOS
  // ================================================

  void _drawAccessory(Canvas canvas) {
    switch (life.accessory) {
      case LifeItem.crown:
        final crown = Path()
          ..moveTo(139, 109)
          ..lineTo(132, 85)
          ..lineTo(151, 96)
          ..lineTo(160, 77)
          ..lineTo(170, 96)
          ..lineTo(188, 85)
          ..lineTo(181, 109)
          ..close();

        canvas.drawPath(
          crown,
          _paint(
            const Color(0xFFF3D17A),
          ),
        );

        canvas.drawPath(
          crown,
          _stroke(
            const Color(0xFFCDA54D),
            2,
          ),
        );

        canvas.drawCircle(
          const Offset(160, 101),
          4,
          _paint(
            const Color(0xFFE999B0),
          ),
        );

        break;

      case LifeItem.bow:
        final bow = Path()
          ..moveTo(160, 184)
          ..lineTo(138, 171)
          ..quadraticBezierTo(130, 184, 138, 197)
          ..lineTo(160, 184)
          ..lineTo(182, 171)
          ..quadraticBezierTo(190, 184, 182, 197)
          ..close();

        canvas.drawPath(
          bow,
          _paint(
            const Color(0xFFDA769E),
          ),
        );

        canvas.drawCircle(
          const Offset(160, 184),
          6,
          _paint(
            const Color(0xFFF1ACCA),
          ),
        );

        break;

      case LifeItem.glasses:
        final frame = _stroke(
          const Color(0xFF56416B),
          3,
        );

        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(
              125, 129, 28, 23,
            ),
            const Radius.circular(8),
          ),
          frame,
        );

        canvas.drawRRect(
          RRect.fromRectAndRadius(
            const Rect.fromLTWH(
              167, 129, 28, 23,
            ),
            const Radius.circular(8),
          ),
          frame,
        );

        canvas.drawLine(
          const Offset(153, 138),
          const Offset(167, 138),
          frame,
        );

        break;

      default:
        break;
    }
  }

  // ================================================
  // DIBUJAR EL PERSONAJE
  // ================================================

  void _drawPet(Canvas canvas) {
    final colors = _petColors;

    const ink = Color(0xFF392D4D);

    // Sombra.

    _oval(
      canvas,
      160, 210, 97, 15,
      const Color(0xFF46355E).withValues(
        alpha: 0.20,
      ),
    );

    canvas.save();

    final movement =
        (progress - 0.5) * 7;

    canvas.translate(
      0,
      movement - (happy ? 8 : 0),
    );

    final body = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          colors[1],
          colors[0],
        ],
      ).createShader(
        const Rect.fromLTWH(
          101, 100, 118, 110,
        ),
      );

    // Cuerpo.

    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(160, 177),
        width: 88,
        height: 70,
      ),
      body,
    );

    _drawEars(canvas);

    // Cabeza.

    canvas.drawOval(
      Rect.fromCenter(
        center: const Offset(160, 143),
        width: 114,
        height: 92,
      ),
      body,
    );

    // Vientre.

    _oval(
      canvas,
      160, 184, 49, 39,
      colors[1],
    );

    // Patas.

    _oval(
      canvas,
      128, 202, 34, 18,
      colors[0],
    );

    _oval(
      canvas,
      192, 202, 34, 18,
      colors[0],
    );

    // Ojos.

    if (happy) {
      final eyes = Path()
        ..moveTo(130, 143)
        ..quadraticBezierTo(139, 130, 148, 143)
        ..moveTo(172, 143)
        ..quadraticBezierTo(181, 130, 190, 143);

      canvas.drawPath(
        eyes,
        _stroke(ink, 3.5),
      );
    } else {
      _oval(
        canvas,
        139, 140, 14, 22,
        ink,
      );

      _oval(
        canvas,
        181, 140, 14, 22,
        ink,
      );

      canvas.drawCircle(
        const Offset(141, 136),
        3,
        _paint(Colors.white),
      );

      canvas.drawCircle(
        const Offset(183, 136),
        3,
        _paint(Colors.white),
      );
    }

    // Mejillas.

    _oval(
      canvas,
      122, 155, 18, 10,
      const Color(0xFFECA6BC),
    );

    _oval(
      canvas,
      198, 155, 18, 10,
      const Color(0xFFECA6BC),
    );

    // Sonrisa.

    final smile = Path()
      ..moveTo(150, 155)
      ..quadraticBezierTo(
        160,
        happy ? 173 : 167,
        170,
        155,
      );

    canvas.drawPath(
      smile,
      _stroke(
        const Color(0xFF66458D),
        3,
      ),
    );

    _drawAccessory(canvas);

    canvas.restore();
  }

  // ================================================
  // PARTICULAS
  // ================================================

  void _drawParticles(Canvas canvas) {
    const positions = [
      Offset(82, 61),
      Offset(237, 77),
      Offset(246, 132),
      Offset(77, 145),
      Offset(96, 38),
      Offset(225, 35),
    ];

    for (var i = 0;
    i < positions.length;
    i++) {
      final position = positions[i];

      final wave =
          (math.sin(
            progress * math.pi * 2 + i,
          ) +
              1) /
              2;

      final radius =
      happy ? 6 + wave * 3 : 3 + wave * 2;

      _star(
        canvas,
        position.dx,
        position.dy - wave * 6,
        radius,
        const Color(0xFFFFF5D0).withValues(
          alpha: 0.35 + wave * 0.55,
        ),
      );
    }

    if (happy) {
      final heart = Path()
        ..moveTo(240, 110)
        ..cubicTo(218, 94, 233, 84, 240, 95)
        ..cubicTo(247, 84, 262, 94, 240, 110)
        ..close();

      canvas.drawPath(
        heart,
        _paint(
          const Color(0xFFE98DB7),
        ),
      );
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;

    canvas.save();

    canvas.scale(
      size.width / 320,
      size.height / 240,
    );

    _drawRoom(canvas);
    _drawPet(canvas);
    _drawParticles(canvas);

    canvas.restore();
  }

  @override
  bool shouldRepaint(
      covariant _PetPainter oldDelegate,
      ) {
    return oldDelegate.progress != progress ||
        oldDelegate.happy != happy ||
        oldDelegate.life.pet != life.pet ||
        oldDelegate.life.room != life.room ||
        oldDelegate.life.accessory != life.accessory;
  }
}