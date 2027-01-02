part of 'asset_viewer_screen.dart';

class _ViewerVideoScrubberPanel extends StatelessWidget {
  const _ViewerVideoScrubberPanel({
    required this.controller,
    required this.scrubFocusNodes,
    required this.closeFocusNode,
    required this.onSeekRelative,
    required this.onClose,
  });

  final VideoPlayerController controller;
  final List<FocusNode> scrubFocusNodes;
  final FocusNode closeFocusNode;
  final ValueChanged<Duration> onSeekRelative;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final orderedFocusNodes = <FocusNode>[
      scrubFocusNodes[4],
      scrubFocusNodes[2],
      scrubFocusNodes[0],
      closeFocusNode,
      scrubFocusNodes[1],
      scrubFocusNodes[3],
      scrubFocusNodes[5],
    ];

    return Center(
      child: ValueListenableBuilder<VideoPlayerValue>(
        valueListenable: controller,
        builder: (context, value, _) {
          final theme = Theme.of(context);
          final duration = value.duration;
          final position = value.position;
          final clampedPosition = position > duration ? duration : position;

          return Shortcuts(
            shortcuts: const <ShortcutActivator, Intent>{
              SingleActivator(LogicalKeyboardKey.arrowLeft):
                  _ScrubberFocusMoveIntent(-1),
              SingleActivator(LogicalKeyboardKey.arrowRight):
                  _ScrubberFocusMoveIntent(1),
              SingleActivator(LogicalKeyboardKey.arrowUp): DoNothingIntent(),
              SingleActivator(LogicalKeyboardKey.arrowDown): DoNothingIntent(),
            },
            child: Actions(
              actions: <Type, Action<Intent>>{
                _ScrubberFocusMoveIntent:
                    CallbackAction<_ScrubberFocusMoveIntent>(
                      onInvoke: (intent) {
                        final currentIndex = orderedFocusNodes.indexWhere(
                          (node) => node.hasFocus,
                        );
                        final safeIndex = currentIndex < 0 ? 0 : currentIndex;
                        final nextIndex = (safeIndex + intent.offset).clamp(
                          0,
                          orderedFocusNodes.length - 1,
                        );
                        orderedFocusNodes[nextIndex].requestFocus();
                        return null;
                      },
                    ),
              },
              child: FocusTraversalGroup(
                policy: OrderedTraversalPolicy(),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: ZoraColors.media.withValues(alpha: 0.82),
                    borderRadius: BorderRadius.circular(Radii.card),
                    border: Border.all(
                      color: ZoraColors.text.withValues(alpha: 0.12),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: Space.s32,
                      vertical: Space.s24,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.video_settings_rounded,
                              color: ZoraColors.text,
                              size: 18,
                            ),
                            const SizedBox(width: Space.s12),
                            Text(
                              'Video scrubber',
                              style: theme.textTheme.titleSmall?.copyWith(
                                color: ZoraColors.text,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: Space.s12),
                        Text(
                          '${_formatVideoPosition(clampedPosition)} / ${_formatVideoPosition(duration)}',
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: ZoraColors.text,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: Space.s8),
                        Text(
                          'Choose a jump size and press OK.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: ZoraColors.text.withValues(alpha: 0.72),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: Space.s24),
                        Wrap(
                          alignment: WrapAlignment.center,
                          spacing: Space.s12,
                          runSpacing: Space.s12,
                          children: [
                            _ViewerVideoScrubActionButton(
                              focusNode: scrubFocusNodes[4],
                              label: '-20s',
                              onPressed: () => onSeekRelative(
                                -_ViewerVideoPlayerState._scrubDurations[2],
                              ),
                            ),
                            _ViewerVideoScrubActionButton(
                              focusNode: scrubFocusNodes[2],
                              label: '-10s',
                              onPressed: () => onSeekRelative(
                                -_ViewerVideoPlayerState._scrubDurations[1],
                              ),
                            ),
                            _ViewerVideoScrubActionButton(
                              focusNode: scrubFocusNodes[0],
                              label: '-5s',
                              onPressed: () => onSeekRelative(
                                -_ViewerVideoPlayerState._scrubDurations[0],
                              ),
                            ),
                            _ViewerVideoScrubActionButton(
                              focusNode: closeFocusNode,
                              icon: Icons.close_rounded,
                              semanticsLabel: 'Close',
                              onPressed: onClose,
                            ),
                            _ViewerVideoScrubActionButton(
                              focusNode: scrubFocusNodes[1],
                              label: '+5s',
                              onPressed: () => onSeekRelative(
                                _ViewerVideoPlayerState._scrubDurations[0],
                              ),
                            ),
                            _ViewerVideoScrubActionButton(
                              focusNode: scrubFocusNodes[3],
                              label: '+10s',
                              onPressed: () => onSeekRelative(
                                _ViewerVideoPlayerState._scrubDurations[1],
                              ),
                            ),
                            _ViewerVideoScrubActionButton(
                              focusNode: scrubFocusNodes[5],
                              label: '+20s',
                              onPressed: () => onSeekRelative(
                                _ViewerVideoPlayerState._scrubDurations[2],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _ViewerVideoScrubActionButton extends StatefulWidget {
  const _ViewerVideoScrubActionButton({
    required this.focusNode,
    required this.onPressed,
    this.label,
    this.icon,
    this.semanticsLabel,
  });

  final FocusNode focusNode;
  final String? label;
  final VoidCallback onPressed;
  final IconData? icon;
  final String? semanticsLabel;

  @override
  State<_ViewerVideoScrubActionButton> createState() =>
      _ViewerVideoScrubActionButtonState();
}

class _ViewerVideoScrubActionButtonState
    extends State<_ViewerVideoScrubActionButton> {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return TvFocusable(
      focusNode: widget.focusNode,
      onPressed: widget.onPressed,
      builder: (context, focusState) {
        final isFocused = focusState.isFocused;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(
            horizontal: Space.s16,
            vertical: Space.s16,
          ),
          decoration: BoxDecoration(
            color: isFocused
                ? ZoraColors.focus.withValues(alpha: 0.24)
                : ZoraColors.text.withValues(alpha: 0.06),
            borderRadius: BorderRadius.circular(Radii.control),
            border: Border.all(
              color: isFocused
                  ? ZoraColors.focus
                  : ZoraColors.text.withValues(alpha: 0.12),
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
            label: widget.semanticsLabel ?? widget.label,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (widget.icon != null) ...[
                  Icon(widget.icon, color: ZoraColors.text, size: 18),
                  if (widget.label != null) const SizedBox(width: Space.s8),
                ],
                if (widget.label != null)
                  Text(
                    widget.label!,
                    style: theme.textTheme.titleSmall?.copyWith(
                      color: ZoraColors.text,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

String _formatVideoPosition(Duration duration) {
  final totalSeconds = duration.inSeconds;
  final hours = totalSeconds ~/ 3600;
  final minutes = (totalSeconds % 3600) ~/ 60;
  final seconds = totalSeconds % 60;
  if (hours > 0) {
    return '$hours:${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
  }
  return '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
}
