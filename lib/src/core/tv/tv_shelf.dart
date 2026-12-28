import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../design_system/foundations/zora_layout.dart';
import 'tv_traversal_policy.dart';

/// A horizontal lazy row that owns left and right: it moves by index and
/// scrolls to build the next item before focusing it, so the last item is
/// always reachable even when the list has not built it yet. Up and down
/// leave the row through [TvTraversalPolicy], which keeps the column and
/// restores the item focused last when focus comes back.
///
/// Adapted from ARIA's `TvShelf`.
class TvShelf extends StatefulWidget {
  const TvShelf({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    required this.itemExtent,
    required this.height,
    this.gap = TvMetrics.gridGap,
    this.padding = EdgeInsets.zero,
    this.bleedRight = 0,
    this.debugLabel,
  });

  /// How far the row runs past its box to the right, so items slide off the
  /// screen edge instead of being cut at the content margin. Ancestors must
  /// not clip horizontally.
  final double bleedRight;

  final int itemCount;

  /// Builds item [index]; give [focusNode] to its `TvFocusable`.
  final Widget Function(BuildContext context, int index, FocusNode focusNode)
  itemBuilder;

  /// Width of one item, without the gap.
  final double itemExtent;
  final double height;
  final double gap;

  /// Room at the ends; focused items scale and need it.
  final EdgeInsets padding;
  final String? debugLabel;

  @override
  State<TvShelf> createState() => _TvShelfState();
}

class _TvShelfState extends State<TvShelf> {
  final _controller = ScrollController();
  final Map<int, FocusNode> _nodes = {};

  double get _stride => widget.itemExtent + widget.gap;

  FocusNode _nodeFor(int index) => _nodes.putIfAbsent(
    index,
    () => FocusNode(debugLabel: '${widget.debugLabel ?? 'shelf'}#$index'),
  );

  int? get _focusedIndex {
    for (final entry in _nodes.entries) {
      if (entry.value.hasPrimaryFocus) return entry.key;
    }
    return null;
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final step = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowRight => 1,
      LogicalKeyboardKey.arrowLeft => -1,
      _ => 0,
    };
    final index = _focusedIndex;
    if (step == 0 || index == null) return KeyEventResult.ignored;
    final target = index + step;
    // Past either end: let the policy move to the region beside it.
    if (target < 0 || target >= widget.itemCount) return KeyEventResult.ignored;
    _focusIndex(target);
    return KeyEventResult.handled;
  }

  void _focusIndex(int index) {
    // A built item scrolls itself into view when it gains focus.
    final node = _nodes[index];
    if (node != null && node.context != null) {
      node.requestFocus();
      return;
    }
    // Not built yet: jump close enough to build it, then focus it.
    if (_controller.hasClients) {
      final position = _controller.position;
      _controller.jumpTo(
        (index * _stride - position.viewportDimension / 2).clamp(
          position.minScrollExtent,
          position.maxScrollExtent,
        ),
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _nodes[index]?.requestFocus();
    });
  }

  @override
  void didUpdateWidget(covariant TvShelf oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Drop nodes for items that no longer exist.
    final stale = _nodes.keys.where((i) => i >= widget.itemCount).toList();
    for (final index in stale) {
      _nodes.remove(index)?.dispose();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    for (final node in _nodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TvRegion(
      debugLabel: widget.debugLabel,
      child: Focus(
        skipTraversal: true,
        canRequestFocus: false,
        onKeyEvent: _onKey,
        child: SizedBox(
          height: widget.height,
          child: LayoutBuilder(
            builder: (context, constraints) => OverflowBox(
              alignment: Alignment.centerLeft,
              minWidth: constraints.maxWidth + widget.bleedRight,
              maxWidth: constraints.maxWidth + widget.bleedRight,
              child: ListView.builder(
                controller: _controller,
                scrollDirection: Axis.horizontal,
                clipBehavior: Clip.hardEdge,
                padding: widget.padding.copyWith(
                  right: widget.padding.right + widget.bleedRight,
                ),
                itemExtent: _stride,
                itemCount: widget.itemCount,
                itemBuilder: (context, index) => Padding(
                  padding: EdgeInsets.only(right: widget.gap),
                  child: widget.itemBuilder(context, index, _nodeFor(index)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
