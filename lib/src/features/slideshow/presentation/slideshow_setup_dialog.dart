import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/design_system/components/zora_buttons.dart';
import '../../../core/design_system/components/zora_focus_frame.dart';
import '../../../core/design_system/foundations/zora_colors.dart';
import '../../../core/design_system/foundations/zora_layout.dart';
import '../../../core/design_system/foundations/zora_typography.dart';
import '../../../core/tv/tv_focusable.dart';

/// How a slideshow plays, chosen in [SlideshowSetupDialog].
class SlideshowOptions {
  const SlideshowOptions({
    required this.durationSeconds,
    this.shuffle = false,
    this.kenBurns = true,
  });

  final int durationSeconds;
  final bool shuffle;

  /// Slow pan and zoom on each photo.
  final bool kenBurns;

  /// The last choice, so the next slideshow starts the same way.
  static SlideshowOptions last = const SlideshowOptions(durationSeconds: 5);

  SlideshowOptions copyWith({
    int? durationSeconds,
    bool? shuffle,
    bool? kenBurns,
  }) => SlideshowOptions(
    durationSeconds: durationSeconds ?? this.durationSeconds,
    shuffle: shuffle ?? this.shuffle,
    kenBurns: kenBurns ?? this.kenBurns,
  );
}

/// Picks the photo interval, shuffle and pan-and-zoom. Choosing an interval
/// starts the slideshow at once; the toggles below change how it plays.
///
/// Rows, top to bottom: Close, intervals, toggles, Cancel. Left and Right
/// stay inside a row; Up and Down move between rows.
class SlideshowSetupDialog extends StatefulWidget {
  const SlideshowSetupDialog({
    super.key,
    required this.photoCount,
    required this.totalAssetCount,
    this.skipsVideos = false,
    this.hasMore = false,
    this.initial,
  });

  static const durationOptions = <int>[2, 3, 5, 8, 12, 20, 30];

  final int photoCount;
  final int totalAssetCount;
  final bool skipsVideos;

  /// More photos load as the slideshow plays, so counts are a lower bound.
  final bool hasMore;
  final SlideshowOptions? initial;

  /// Shows the dialog and remembers the choice in [SlideshowOptions.last].
  static Future<SlideshowOptions?> show(
    BuildContext context, {
    required int photoCount,
    required int totalAssetCount,
    bool skipsVideos = false,
    bool hasMore = false,
  }) async {
    final options = await showDialog<SlideshowOptions>(
      context: context,
      builder: (_) => SlideshowSetupDialog(
        photoCount: photoCount,
        totalAssetCount: totalAssetCount,
        skipsVideos: skipsVideos,
        hasMore: hasMore,
        initial: SlideshowOptions.last,
      ),
    );
    if (options != null) SlideshowOptions.last = options;
    return options;
  }

  @override
  State<SlideshowSetupDialog> createState() => _SlideshowSetupDialogState();
}

class _SlideshowSetupDialogState extends State<SlideshowSetupDialog> {
  late SlideshowOptions _options;
  late final List<FocusNode> _durationNodes;
  final _shuffleNode = FocusNode(debugLabel: 'slideshow-shuffle');
  final _kenBurnsNode = FocusNode(debugLabel: 'slideshow-kenburns');
  final _closeNode = FocusNode(debugLabel: 'slideshow-close');
  final _cancelNode = FocusNode(debugLabel: 'slideshow-cancel');

  static const _durations = SlideshowSetupDialog.durationOptions;

  @override
  void initState() {
    super.initState();
    final initial =
        widget.initial ?? const SlideshowOptions(durationSeconds: 5);
    _options = _durations.contains(initial.durationSeconds)
        ? initial
        : initial.copyWith(durationSeconds: _durations.first);
    _durationNodes = [
      for (var i = 0; i < _durations.length; i++)
        FocusNode(debugLabel: 'slideshow-duration-$i'),
    ];
  }

  @override
  void dispose() {
    for (final node in [
      ..._durationNodes,
      _shuffleNode,
      _kenBurnsNode,
      _closeNode,
      _cancelNode,
    ]) {
      node.dispose();
    }
    super.dispose();
  }

  List<List<FocusNode>> get _rows => [
    [_closeNode],
    _durationNodes,
    [_shuffleNode, _kenBurnsNode],
    [_cancelNode],
  ];

  (int, int) get _focus {
    final rows = _rows;
    for (var r = 0; r < rows.length; r++) {
      final c = rows[r].indexWhere((node) => node.hasFocus);
      if (c >= 0) return (r, c);
    }
    return (1, 0);
  }

  int get _selectedDurationIndex {
    final index = _durations.indexOf(_options.durationSeconds);
    return index < 0 ? 0 : index;
  }

  void _moveHorizontally(int delta) {
    final (r, c) = _focus;
    final row = _rows[r];
    if (row.length < 2) return;
    row[(c + delta + row.length) % row.length].requestFocus();
  }

  void _moveVertically(int delta) {
    final (r, _) = _focus;
    final target = (r + delta).clamp(0, _rows.length - 1);
    if (target == r) return;
    final row = _rows[target];
    (identical(row, _durationNodes) ? row[_selectedDurationIndex] : row.first)
        .requestFocus();
  }

  void _start(int seconds) =>
      Navigator.of(context).pop(_options.copyWith(durationSeconds: seconds));

  @override
  Widget build(BuildContext context) {
    final count = '${widget.photoCount}${widget.hasMore ? '+' : ''}';
    final photos = '$count ${widget.photoCount == 1 ? 'photo' : 'photos'}';
    return Shortcuts(
      shortcuts: const <ShortcutActivator, Intent>{
        SingleActivator(LogicalKeyboardKey.arrowLeft): _MoveIntent(-1, 0),
        SingleActivator(LogicalKeyboardKey.arrowRight): _MoveIntent(1, 0),
        SingleActivator(LogicalKeyboardKey.arrowUp): _MoveIntent(0, -1),
        SingleActivator(LogicalKeyboardKey.arrowDown): _MoveIntent(0, 1),
        SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _MoveIntent: CallbackAction<_MoveIntent>(
            onInvoke: (intent) {
              if (intent.dx != 0) _moveHorizontally(intent.dx);
              if (intent.dy != 0) _moveVertically(intent.dy);
              return null;
            },
          ),
          DismissIntent: CallbackAction<DismissIntent>(
            onInvoke: (_) {
              Navigator.of(context).pop();
              return null;
            },
          ),
        },
        child: Dialog(
          backgroundColor: ZoraColors.surfaceRaised,
          insetPadding: const EdgeInsets.all(Space.s32),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(Radii.card),
            side: const BorderSide(color: ZoraColors.borderSubtle),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: Padding(
              padding: const EdgeInsets.all(Space.s24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Expanded(
                        child: Text('Start slideshow', style: ZoraType.h2),
                      ),
                      ZoraIconButton(
                        icon: Icons.close_rounded,
                        label: 'Close',
                        showLabelOnFocus: false,
                        focusNode: _closeNode,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: Space.s8),
                  Text(
                    widget.skipsVideos
                        ? 'Videos are skipped. Choose how long each photo '
                              'stays on screen.'
                        : 'Choose how long each photo stays on screen.',
                    style: ZoraType.bodyLarge.copyWith(
                      color: ZoraColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: Space.s4),
                  Text(
                    '$photos · ${widget.totalAssetCount} items in this view',
                    style: ZoraType.secondary.copyWith(
                      color: ZoraColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: Space.s16),
                  // Every interval fits in one row: no scrolling, and the
                  // focused option's scale has room inside the dialog.
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: Space.s8),
                    child: Row(
                      children: [
                        for (var i = 0; i < _durations.length; i++) ...[
                          if (i > 0) const SizedBox(width: Space.s8),
                          Expanded(
                            child: _DurationOption(
                              seconds: _durations[i],
                              isSelected: i == _selectedDurationIndex,
                              focusNode: _durationNodes[i],
                              autofocus: i == _selectedDurationIndex,
                              onPressed: () => _start(_durations[i]),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(height: Space.s12),
                  Row(
                    children: [
                      ZoraChip(
                        label: 'Shuffle',
                        icon: Icons.shuffle_rounded,
                        selected: _options.shuffle,
                        focusNode: _shuffleNode,
                        onPressed: () => setState(
                          () => _options = _options.copyWith(
                            shuffle: !_options.shuffle,
                          ),
                        ),
                      ),
                      const SizedBox(width: Space.s8),
                      ZoraChip(
                        label: 'Pan and zoom',
                        icon: Icons.motion_photos_on_outlined,
                        selected: _options.kenBurns,
                        focusNode: _kenBurnsNode,
                        onPressed: () => setState(
                          () => _options = _options.copyWith(
                            kenBurns: !_options.kenBurns,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: Space.s16),
                  ZoraButton(
                    label: 'Cancel',
                    focusNode: _cancelNode,
                    expand: true,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _MoveIntent extends Intent {
  const _MoveIntent(this.dx, this.dy);

  final int dx;
  final int dy;
}

class _DurationOption extends StatelessWidget {
  const _DurationOption({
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
  Widget build(BuildContext context) {
    return SizedBox(
      height: 88,
      child: TvFocusable(
        focusNode: focusNode,
        autofocus: autofocus,
        onPressed: onPressed,
        semanticLabel: '$seconds seconds',
        builder: (context, focusState) {
          final colors = ZoraControlColors.resolve(
            focused: focusState.isFocused,
            selected: isSelected,
          );
          return ZoraControlSurface(
            colors: colors,
            focused: focusState.isFocused,
            radius: Radii.card,
            scale: TvMetrics.focusScale,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$seconds',
                  style: ZoraType.h2.copyWith(color: colors.ink, height: 1.1),
                ),
                Text(
                  'sec',
                  maxLines: 1,
                  style: ZoraType.label.copyWith(color: colors.ink),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
