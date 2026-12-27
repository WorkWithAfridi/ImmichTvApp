part of 'asset_viewer_screen.dart';

class _SlideshowConfigDialog extends StatefulWidget {
  const _SlideshowConfigDialog({
    required this.durationOptions,
    required this.photoCount,
    required this.currentAssetIsVideo,
    required this.totalAssetCount,
    required this.initialDurationSeconds,
  });

  final List<int> durationOptions;
  final int photoCount;
  final bool currentAssetIsVideo;
  final int totalAssetCount;
  final int initialDurationSeconds;

  @override
  State<_SlideshowConfigDialog> createState() => _SlideshowConfigDialogState();
}

class _SlideshowConfigDialogState extends State<_SlideshowConfigDialog> {
  late int _selectedSeconds;
  late final List<FocusNode> _focusNodes;
  static const _durationItemExtent = 124.0;

  late final FocusNode _closeFocusNode;
  late final FocusNode _cancelFocusNode;
  late final ScrollController _durationScrollController;

  @override
  void initState() {
    super.initState();
    _selectedSeconds =
        widget.durationOptions.contains(widget.initialDurationSeconds)
        ? widget.initialDurationSeconds
        : widget.durationOptions.first;
    _focusNodes = List<FocusNode>.generate(
      widget.durationOptions.length,
      (index) => FocusNode(debugLabel: 'slideshow-duration-$index'),
    );
    _closeFocusNode = FocusNode(debugLabel: 'slideshow-close');
    _cancelFocusNode = FocusNode(debugLabel: 'slideshow-cancel');
    _durationScrollController = ScrollController();
  }

  @override
  void dispose() {
    for (final node in _focusNodes) {
      node.dispose();
    }
    _closeFocusNode.dispose();
    _cancelFocusNode.dispose();
    _durationScrollController.dispose();
    super.dispose();
  }

  List<FocusNode> get _navigationOrder => <FocusNode>[
    ..._focusNodes,
    _cancelFocusNode,
    _closeFocusNode,
  ];

  int get _currentFocusIndex {
    final index = _navigationOrder.indexWhere((node) => node.hasFocus);
    return index < 0 ? 0 : index;
  }

  void _focusDuration(int index) {
    final count = _focusNodes.length;
    if (count == 0) {
      return;
    }
    final target = index.clamp(0, count - 1);
    _focusNodes[target].requestFocus();
    _scrollDurationIntoView(target);
  }

  /// Left/right stay inside the duration row.
  void _moveHorizontally(int delta) {
    final current = _currentFocusIndex;
    if (current >= _focusNodes.length) {
      _focusDuration(delta < 0 ? _focusNodes.length - 1 : 0);
      return;
    }
    final count = _focusNodes.length;
    _focusDuration((current + delta + count) % count);
  }

  /// Up/down move between the duration row and the buttons below it.
  void _moveVertically(int delta) {
    final current = _currentFocusIndex;
    final cancelIndex = _focusNodes.length;
    final closeIndex = cancelIndex + 1;

    if (delta > 0) {
      _cancelFocusNode.requestFocus();
      return;
    }

    if (current == cancelIndex) {
      _focusDuration(_selectedDurationIndex);
    } else if (current == closeIndex) {
      _focusDuration(_selectedDurationIndex);
    } else {
      _closeFocusNode.requestFocus();
    }
  }

  int get _selectedDurationIndex {
    final index = widget.durationOptions.indexOf(_selectedSeconds);
    return index < 0 ? 0 : index;
  }

  void _scrollDurationIntoView(int index) {
    if (!_durationScrollController.hasClients) {
      return;
    }
    final maxScroll = _durationScrollController.position.maxScrollExtent;
    final target = (index * _durationItemExtent).clamp(0.0, maxScroll);
    _durationScrollController.animateTo(
      target.toDouble(),
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOutCubic,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Shortcuts(
      shortcuts: <ShortcutActivator, Intent>{
        const SingleActivator(LogicalKeyboardKey.arrowLeft):
            _DialogHorizontalIntent(-1),
        const SingleActivator(LogicalKeyboardKey.arrowRight):
            _DialogHorizontalIntent(1),
        const SingleActivator(LogicalKeyboardKey.arrowUp):
            _DialogVerticalIntent(-1),
        const SingleActivator(LogicalKeyboardKey.arrowDown):
            _DialogVerticalIntent(1),
        const SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          _DialogHorizontalIntent: CallbackAction<_DialogHorizontalIntent>(
            onInvoke: (intent) {
              _moveHorizontally(intent.delta);
              return null;
            },
          ),
          _DialogVerticalIntent: CallbackAction<_DialogVerticalIntent>(
            onInvoke: (intent) {
              _moveVertically(intent.delta);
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
                        focusNode: _closeFocusNode,
                        onPressed: () => Navigator.of(context).pop(),
                      ),
                    ],
                  ),
                  const SizedBox(height: Space.s8),
                  Text(
                    widget.currentAssetIsVideo
                        ? 'Videos are skipped. Playback starts from the first '
                              'photo in this set.'
                        : 'Choose how long each photo stays on screen.',
                    style: ZoraType.bodyLarge.copyWith(
                      color: ZoraColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: Space.s4),
                  Text(
                    '$photoLabel · ${widget.totalAssetCount} items in this view',
                    style: ZoraType.secondary.copyWith(
                      color: ZoraColors.textMuted,
                    ),
                  ),
                  const SizedBox(height: Space.s16),
                  SizedBox(
                    height: 104,
                    child: ListView.builder(
                      controller: _durationScrollController,
                      scrollDirection: Axis.horizontal,
                      clipBehavior: Clip.none,
                      padding: const EdgeInsets.symmetric(vertical: Space.s8),
                      itemCount: widget.durationOptions.length,
                      itemBuilder: (context, index) {
                        return Padding(
                          padding: const EdgeInsets.only(right: Space.s12),
                          child: _SlideshowDurationOption(
                            seconds: widget.durationOptions[index],
                            isSelected:
                                widget.durationOptions[index] ==
                                _selectedSeconds,
                            focusNode: _focusNodes[index],
                            autofocus: index == 0,
                            onPressed: () => Navigator.of(
                              context,
                            ).pop(widget.durationOptions[index]),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: Space.s16),
                  ZoraButton(
                    label: 'Cancel',
                    focusNode: _cancelFocusNode,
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

  String get photoLabel =>
      '${widget.photoCount} ${widget.photoCount == 1 ? 'photo' : 'photos'}';
}

class _DialogHorizontalIntent extends Intent {
  const _DialogHorizontalIntent(this.delta);

  final int delta;
}

class _DialogVerticalIntent extends Intent {
  const _DialogVerticalIntent(this.delta);

  final int delta;
}
