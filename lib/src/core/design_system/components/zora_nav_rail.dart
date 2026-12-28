import 'package:flutter/material.dart';

import '../../tv/tv_focusable.dart';
import '../../tv/tv_traversal_policy.dart';
import '../foundations/zora_colors.dart';
import '../foundations/zora_layout.dart';
import '../foundations/zora_typography.dart';
import 'zora_focus_frame.dart';

/// One destination in a [ZoraNavRail].
class ZoraNavDestination {
  const ZoraNavDestination({
    required this.icon,
    required this.label,
    this.selectedIcon,
  });

  final IconData icon;
  final IconData? selectedIcon;
  final String label;
}

/// The TV navigation rail: icons only while content has focus, icons and
/// labels while the rail has focus. It expands over the content instead of
/// pushing it, so the grid never re-lays out on a focus change.
///
/// Up and down move between destinations; select opens one. Right (and the
/// left edge of the content) cross between rail and content through
/// [TvTraversalPolicy], which restores the last focused item on each side.
class ZoraNavRail extends StatefulWidget {
  const ZoraNavRail({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelected,
    required this.focusNodes,
    this.header,
    this.headerLabel,
    this.footerCount = 0,
  }) : assert(focusNodes.length == destinations.length);

  final List<ZoraNavDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelected;

  /// One per destination, owned by the caller so Back can return to the
  /// selected destination.
  final List<FocusNode> focusNodes;

  /// Shown above the destinations, aligned with the icons (a logo).
  final Widget? header;

  /// Shown beside [header] while expanded.
  final String? headerLabel;

  /// How many destinations at the end sit at the bottom (Settings).
  final int footerCount;

  /// Total width while collapsed: inset, icon column, gap.
  static const collapsedWidth = _inset + _itemCollapsed + Space.s16;
  static const expandedWidth = _inset + TvMetrics.railExpanded;
  // The icon pill's own padding makes up the rest of the screen margin.
  static const _inset = TvMetrics.safeHorizontal - Space.s8;
  static const _itemCollapsed = 56.0;

  @override
  State<ZoraNavRail> createState() => _ZoraNavRailState();
}

class _ZoraNavRailState extends State<ZoraNavRail> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final duration = ZoraMotion.of(context, ZoraMotion.navigation);
    final count = widget.destinations.length;
    final mainCount = count - widget.footerCount;

    // Eight destinations plus the logo must fit a 540 dp tall window
    // (a TV without the canvas), so gaps stay tight.
    Widget item(int index) => Padding(
      padding: const EdgeInsets.only(bottom: Space.s4),
      child: _RailItem(
        destination: widget.destinations[index],
        selected: index == widget.selectedIndex,
        expanded: _expanded,
        focusNode: widget.focusNodes[index],
        onPressed: () => widget.onSelected(index),
      ),
    );

    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onFocusChange: (hasFocus) {
        if (hasFocus && !_expanded) {
          // Entering the rail always lands on the open destination, not on
          // whichever item lines up with the content focus.
          final selected = widget.focusNodes[widget.selectedIndex];
          if (!selected.hasPrimaryFocus) selected.requestFocus();
        }
        if (hasFocus != _expanded) setState(() => _expanded = hasFocus);
      },
      child: TvRegion(
        debugLabel: 'nav-rail',
        child: AnimatedContainer(
          duration: duration,
          curve: ZoraMotion.standard,
          width: _expanded
              ? ZoraNavRail.expandedWidth
              : ZoraNavRail.collapsedWidth,
          decoration: BoxDecoration(
            color: _expanded ? ZoraColors.surface : ZoraColors.transparent,
            // No border while collapsed: even a transparent one takes width.
            border: _expanded
                ? const Border(
                    right: BorderSide(color: ZoraColors.borderSubtle),
                  )
                : null,
          ),
          padding: const EdgeInsets.fromLTRB(
            ZoraNavRail._inset,
            TvMetrics.safeVertical,
            Space.s16,
            TvMetrics.safeVertical,
          ),
          child: ClipRect(
            // Settings sits at the bottom; in a window too short for every
            // destination the rail scrolls instead of overflowing.
            child: LayoutBuilder(
              builder: (context, constraints) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: constraints.maxHeight),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (widget.header != null)
                          SizedBox(
                            height: TvMetrics.controlHeight,
                            child: Row(
                              children: [
                                SizedBox(
                                  width: ZoraNavRail._itemCollapsed,
                                  child: Center(child: widget.header),
                                ),
                                if (_expanded && widget.headerLabel != null)
                                  Flexible(
                                    child: Text(
                                      widget.headerLabel!,
                                      maxLines: 1,
                                      softWrap: false,
                                      overflow: TextOverflow.fade,
                                      style: ZoraType.title,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        const SizedBox(height: Space.s12),
                        for (var i = 0; i < mainCount; i++) item(i),
                        const Spacer(),
                        for (var i = mainCount; i < count; i++) item(i),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({
    required this.destination,
    required this.selected,
    required this.expanded,
    required this.focusNode,
    required this.onPressed,
  });

  final ZoraNavDestination destination;
  final bool selected;
  final bool expanded;
  final FocusNode focusNode;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return TvFocusable(
      focusNode: focusNode,
      onPressed: onPressed,
      semanticLabel: destination.label,
      builder: (context, state) {
        final colors = ZoraControlColors.resolve(
          focused: state.isActive,
          selected: selected,
          quiet: true,
        );
        return Semantics(
          selected: selected,
          child: Tooltip(
            message: expanded ? '' : destination.label,
            child: ZoraControlSurface(
              colors: colors,
              focused: state.isActive,
              scale: 1,
              height: TvMetrics.controlHeight,
              width: expanded ? double.infinity : ZoraNavRail._itemCollapsed,
              child: Row(
                children: [
                  SizedBox(
                    width: ZoraNavRail._itemCollapsed - 2,
                    child: Icon(
                      selected
                          ? destination.selectedIcon ?? destination.icon
                          : destination.icon,
                      size: TvMetrics.iconSize,
                      color: colors.ink,
                    ),
                  ),
                  if (expanded)
                    Expanded(
                      child: Text(
                        destination.label,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.fade,
                        style: ZoraType.control.copyWith(color: colors.ink),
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
