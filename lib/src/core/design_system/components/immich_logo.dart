import 'dart:math';

import 'package:flutter/material.dart';

/// Animated ZORA brand mark: eight gray petals around an open centre, drawn
/// with a painter so it stays sharp at any TV density. The launcher icon, TV
/// banner and store art are generated from the same geometry by
/// `tool/brand/zora_mark.py`; keep the two in sync.
class ImmichLogo extends StatefulWidget {
  const ImmichLogo({
    super.key,
    required this.size,
    this.duration = const Duration(milliseconds: 1400),
  });

  final double size;
  final Duration duration;

  @override
  State<ImmichLogo> createState() => _ImmichLogoState();
}

class _ImmichLogoState extends State<ImmichLogo>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: widget.duration);
    _controller.forward();
  }

  @override
  void didUpdateWidget(covariant ImmichLogo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Immich TV',
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) {
            final value = _controller.value;
            final petalScales = List<double>.generate(8, (index) {
              final start = index * 0.055;
              return const Interval(
                0,
                0.45,
                curve: Curves.easeOutBack,
              ).transform(((value - start) / (1 - start)).clamp(0, 1));
            });
            final rotation =
                -0.35 + 0.35 * Curves.easeOutCubic.transform(value);
            return SizedBox(
              width: widget.size,
              height: widget.size,
              child: CustomPaint(
                painter: ImmichFlowerPainter(
                  petalScales: petalScales,
                  rotation: rotation,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class ImmichFlowerPainter extends CustomPainter {
  const ImmichFlowerPainter({
    required this.petalScales,
    required this.rotation,
  });

  // Clockwise from the top, light to dark. Keep in sync with PETAL_GRAYS,
  // ORBIT, RADIUS and PETAL_ALPHA in tool/brand/zora_mark.py.
  static const _petalGrays = <int>[245, 230, 210, 190, 170, 150, 130, 110];
  static const _orbitRatio = 0.25;
  static const _radiusRatio = 0.17;
  static const _petalAlpha = 0.92;

  final List<double> petalScales;
  final double rotation;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final petalRadius = size.width * _radiusRatio;

    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(rotation);

    Offset petalOffset(int index) {
      final angle = index * 2 * pi / _petalGrays.length - pi / 2;
      final orbit = size.width * _orbitRatio;
      return Offset(cos(angle) * orbit, sin(angle) * orbit);
    }

    Paint petalPaint(int index) => Paint()
      ..color = Color.fromARGB(
        (255 * _petalAlpha).round(),
        _petalGrays[index],
        _petalGrays[index],
        _petalGrays[index],
      )
      ..style = PaintingStyle.fill;

    for (var index = 0; index < _petalGrays.length; index++) {
      final scale = petalScales[index];
      if (scale <= 0) {
        continue;
      }
      canvas.drawCircle(
        petalOffset(index),
        petalRadius * scale,
        petalPaint(index),
      );
    }

    // Close the pinwheel: the first petal also overlaps the last, so every
    // petal sits over its clockwise predecessor.
    final last = _petalGrays.length - 1;
    if (petalScales[0] > 0 && petalScales[last] > 0) {
      canvas.save();
      canvas.clipPath(
        Path()..addOval(
          Rect.fromCircle(
            center: petalOffset(last),
            radius: petalRadius * petalScales[last],
          ),
        ),
      );
      canvas.drawCircle(
        petalOffset(0),
        petalRadius * petalScales[0],
        petalPaint(0),
      );
      canvas.restore();
    }

    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant ImmichFlowerPainter oldDelegate) {
    return rotation != oldDelegate.rotation ||
        !_sameScales(petalScales, oldDelegate.petalScales);
  }

  static bool _sameScales(List<double> a, List<double> b) {
    if (a.length != b.length) {
      return false;
    }
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) {
        return false;
      }
    }
    return true;
  }
}
