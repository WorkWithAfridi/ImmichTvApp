import 'package:flutter/widgets.dart';

/// Slow pan and zoom over [child], once, for [duration].
///
/// [seed] picks one of eight movements so consecutive photos drift in
/// different directions. Motion stays within 12 % so a contained photo never
/// leaves its frame by much, and disabled animations show it still.
class KenBurns extends StatefulWidget {
  const KenBurns({
    super.key,
    required this.child,
    required this.duration,
    this.seed = 0,
    this.enabled = true,
  });

  final Widget child;
  final Duration duration;
  final int seed;
  final bool enabled;

  static const maxScale = 1.12;

  @override
  State<KenBurns> createState() => _KenBurnsState();
}

class _KenBurnsState extends State<KenBurns>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );

  static const _corners = <Alignment>[
    Alignment.topLeft,
    Alignment.topRight,
    Alignment.bottomRight,
    Alignment.bottomLeft,
  ];

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(covariant KenBurns oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.duration != widget.duration) {
      _controller.duration = widget.duration;
    }
    _sync();
  }

  /// Runs while enabled, pauses where it is otherwise (e.g. a paused
  /// slideshow), and stays still when the platform disables animations.
  void _sync() {
    final still = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.enabled && !still) {
      if (!_controller.isAnimating && !_controller.isCompleted) {
        _controller.forward();
      }
    } else {
      _controller.stop();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final seed = widget.seed.abs();
    final zoomIn = seed.isEven;
    final from = _corners[seed % _corners.length];
    final to = _corners[(seed + 2) % _corners.length];
    return ClipRect(
      child: AnimatedBuilder(
        animation: _controller,
        child: widget.child,
        builder: (context, child) {
          final t = Curves.easeInOut.transform(_controller.value);
          final progress = zoomIn ? t : 1 - t;
          final scale = 1 + (KenBurns.maxScale - 1) * progress;
          return Transform.scale(
            scale: scale,
            alignment: Alignment.lerp(from, to, t)!,
            child: child,
          );
        },
      ),
    );
  }
}
