part of 'asset_viewer_screen.dart';

class _ChromeVisibility extends StatelessWidget {
  const _ChromeVisibility({
    required this.visible,
    required this.child,
  });

  final bool visible;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return AnimatedOpacity(
      opacity: visible ? 1 : 0,
      duration: const Duration(milliseconds: 180),
      child: IgnorePointer(
        ignoring: !visible,
        child: child,
      ),
    );
  }
}

class _ViewerIconActionButton extends StatefulWidget {
  const _ViewerIconActionButton({
    required this.onPressed,
    this.icon,
    this.label,
    this.crossedOut = false,
    this.enabled = true,
    this.focusNode,
    this.onFocusChange,
    this.selected = false,
    this.semanticsLabel,
  }) : assert(icon != null || label != null);

  final IconData? icon;
  final String? label;
  final bool crossedOut;
  final VoidCallback onPressed;
  final bool enabled;
  final FocusNode? focusNode;
  final ValueChanged<bool>? onFocusChange;
  final bool selected;
  final String? semanticsLabel;

  @override
  State<_ViewerIconActionButton> createState() => _ViewerIconActionButtonState();
}

class _ViewerIconActionButtonState extends State<_ViewerIconActionButton> {
  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      enabled: widget.enabled,
      focusNode: widget.focusNode,
      onPressed: widget.enabled ? widget.onPressed : () {},
      onFocusChange: widget.onFocusChange,
      builder: (context, focusState) {
        final isFocused = focusState.isFocused;
        final isEnabled = focusState.enabled;

        return AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: !isEnabled
                ? ZoraColors.media.withValues(alpha: 0.08)
                : isFocused
                ? ZoraColors.focus.withValues(alpha: 0.24)
                : widget.selected
                ? ZoraColors.textSecondary.withValues(alpha: 0.42)
                : ZoraColors.media.withValues(alpha: 0.18),
            shape: BoxShape.circle,
            border: Border.all(
              color: isFocused
                  ? ZoraColors.focus
                  : ZoraColors.text.withValues(alpha: isEnabled ? 0.14 : 0.06),
              width: isFocused ? 2.4 : 1.2,
            ),
            boxShadow: isFocused
                ? [
                    BoxShadow(
                      color: ZoraColors.focusHalo,
                      blurRadius: 22,
                      spreadRadius: 2,
                    ),
                  ]
                : const [],
          ),
          child: Semantics(
            button: true,
            enabled: isEnabled,
            selected: widget.selected,
            label: widget.semanticsLabel,
            child: ExcludeSemantics(
              child: widget.label == null
                  ? Icon(
                      widget.icon,
                      size: 18,
                      color: isEnabled
                          ? ZoraColors.text
                          : ZoraColors.text.withValues(alpha: 0.36),
                    )
                  : Stack(
                      alignment: Alignment.center,
                      children: [
                        Text(
                          widget.label!,
                          style: TextStyle(
                            color: isEnabled
                                ? ZoraColors.text
                                : ZoraColors.text.withValues(alpha: 0.36),
                            fontSize: 10,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.3,
                          ),
                        ),
                        if (widget.crossedOut)
                          Transform.rotate(
                            angle: -0.58,
                            child: Container(
                              key: const ValueKey<String>(
                                'hdr-playback-disabled-slash',
                              ),
                              width: 27,
                              height: 1.8,
                              decoration: BoxDecoration(
                                color: isEnabled
                                    ? ZoraColors.text
                                    : ZoraColors.text.withValues(alpha: 0.36),
                                borderRadius: BorderRadius.circular(2),
                              ),
                            ),
                          ),
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }
}

class _ViewerWallpaperClock extends StatelessWidget {
  const _ViewerWallpaperClock({required this.now});

  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: ZoraColors.media.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(Radii.card),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: Space.s16,
          vertical: Space.s12,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              _formatWallpaperTime(now),
              style: theme.textTheme.headlineSmall?.copyWith(
                color: ZoraColors.text,
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              _formatWallpaperDate(now),
              style: theme.textTheme.bodyMedium?.copyWith(
                color: ZoraColors.text.withValues(alpha: 0.84),
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

String _formatWallpaperTime(DateTime value) {
  final hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
  final minute = value.minute.toString().padLeft(2, '0');
  final period = value.hour >= 12 ? 'PM' : 'AM';
  return '$hour:$minute $period';
}

String _formatWallpaperDate(DateTime value) {
  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${weekdays[value.weekday - 1]} ${value.day} ${months[value.month - 1]}';
}

class _SlideshowDurationOption extends StatefulWidget {
  const _SlideshowDurationOption({
    required this.seconds,
    required this.isSelected,
    required this.onPressed,
    this.focusNode,
    this.autofocus = false,
  });

  final int seconds;
  final bool isSelected;
  final bool autofocus;
  final VoidCallback onPressed;
  final FocusNode? focusNode;

  @override
  State<_SlideshowDurationOption> createState() =>
      _SlideshowDurationOptionState();
}

class _SlideshowDurationOptionState extends State<_SlideshowDurationOption> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return SizedBox(
      width: 112,
      height: 88,
      child: TvFocusable(
        focusNode: widget.focusNode,
        autofocus: widget.autofocus,
        onPressed: widget.onPressed,
        builder: (context, focusState) {
          final isFocused = focusState.isFocused;
          final isSelected = widget.isSelected;

          return AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(
              horizontal: Space.s16,
              vertical: Space.s12,
            ),
            decoration: BoxDecoration(
              color: isSelected
                  ? ZoraColors.focus.withValues(alpha: 0.18)
                  : ZoraColors.text.withValues(alpha: 0.05),
              borderRadius: BorderRadius.circular(Radii.card),
              border: Border.all(
                color: isFocused || isSelected
                    ? ZoraColors.focus
                    : ZoraColors.text.withValues(alpha: 0.1),
                width: isFocused ? 2.4 : (isSelected ? 1.8 : 1),
              ),
              boxShadow: isFocused
                  ? [
                      BoxShadow(
                        color: ZoraColors.focusHalo,
                        blurRadius: 22,
                        spreadRadius: 2,
                      ),
                    ]
                  : const [],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${widget.seconds}',
                  style: theme.textTheme.headlineSmall?.copyWith(
                    color: ZoraColors.text,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'seconds',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: ZoraColors.text.withValues(alpha: 0.72),
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _ViewerArrow extends StatelessWidget {
  const _ViewerArrow({
    required this.icon,
    required this.enabled,
    required this.onPressed,
  });

  final IconData icon;
  final bool enabled;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: IconButton.filledTonal(
        onPressed: enabled ? onPressed : null,
        iconSize: 28,
        style: IconButton.styleFrom(
          backgroundColor: const Color(0xB30C151A),
          disabledBackgroundColor: const Color(0x400C151A),
          foregroundColor: ZoraColors.text,
          disabledForegroundColor: ZoraColors.textMuted,
          minimumSize: const Size(48, 48),
          fixedSize: const Size(48, 48),
          shape: const CircleBorder(),
          padding: EdgeInsets.zero,
        ),
        icon: Icon(icon),
      ),
    );
  }
}

class _PreviousIntent extends Intent {
  const _PreviousIntent();
}

class _NextIntent extends Intent {
  const _NextIntent();
}

class _FocusActionsIntent extends Intent {
  const _FocusActionsIntent();
}

class _FocusViewerIntent extends Intent {
  const _FocusViewerIntent();
}
