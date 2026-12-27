import 'package:flutter/widgets.dart';

/// A part of a TV screen that focus moves into and out of as one: the nav
/// rail, a row of chips, a shelf, a grid, the viewer controls, a dialog's
/// actions. It remembers the child focused last and gives focus back to it on
/// the way in, instead of the geometrically nearest child.
///
/// Adapted from ARIA's TV focus system (StillWave `tv_focus.dart`).
class TvRegion extends StatefulWidget {
  const TvRegion({
    super.key,
    required this.child,
    this.debugLabel,
    this.primary = false,
  });

  final Widget child;
  final String? debugLabel;

  /// Marks the main content of a page (its grid or list). When focus enters
  /// an enclosing region with nothing remembered, it lands here first rather
  /// than on header chips above it.
  final bool primary;

  /// The region around [context], if any.
  static TvRegionState? maybeOf(BuildContext context) =>
      context.findAncestorStateOfType<TvRegionState>();

  @override
  State<TvRegion> createState() => TvRegionState();
}

class TvRegionState extends State<TvRegion> {
  late final FocusNode _node = FocusNode(
    debugLabel: widget.debugLabel ?? 'TvRegion',
    skipTraversal: true,
    canRequestFocus: false,
  );
  FocusNode? _last;

  FocusNode get node => _node;

  @override
  void initState() {
    super.initState();
    TvTraversalPolicy._regions[_node] = this;
    FocusManager.instance.addListener(_remember);
  }

  void _remember() {
    final focus = FocusManager.instance.primaryFocus;
    if (focus != null && focus != _node && focus.ancestors.contains(_node)) {
      _last = focus;
    }
  }

  /// Whether [node] belongs to a mounted widget (and can take focus). A
  /// node can briefly outlive its element while a section is swapped.
  static bool _isLive(FocusNode node, {bool focusable = true}) {
    final context = node.context;
    if (context == null || !context.mounted) return false;
    return !focusable || (node.canRequestFocus && !node.skipTraversal);
  }

  /// The child to focus on the way in, if it is still mounted and focusable.
  FocusNode? get remembered {
    final last = _last;
    if (last == null || !_isLive(last)) return null;
    return last.ancestors.contains(_node) ? last : null;
  }

  /// Focuses the remembered child, else the first one in a nested
  /// [TvRegion.primary] region, else the first focusable one.
  bool focusRememberedOrFirst() {
    FocusNode? firstIn(FocusNode node) =>
        node.traversalDescendants.where(_isLive).firstOrNull;
    FocusNode? primary;
    for (final entry in TvTraversalPolicy._regions.entries) {
      if (entry.value.mounted &&
          entry.value.widget.primary &&
          _isLive(entry.key, focusable: false) &&
          entry.key.ancestors.contains(_node)) {
        primary = firstIn(entry.key);
        if (primary != null) break;
      }
    }
    final target = remembered ?? primary ?? firstIn(_node);
    if (target == null) return false;
    target.requestFocus();
    return true;
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_remember);
    TvTraversalPolicy._regions.remove(_node);
    _node.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Focus(focusNode: _node, child: widget.child);
}

/// Row-and-column traversal for TV. Inside a [TvRegion], arrows move to the
/// nearest element in that direction, preferring the same column (up/down) or
/// row (left/right). At the region's edge they move to the nearest region
/// beside it and land on the element focused there last, or else the one
/// aligned with the current element. Outside regions it behaves like
/// Flutter's directional policy.
class TvTraversalPolicy extends ReadingOrderTraversalPolicy {
  TvTraversalPolicy({super.requestFocusCallback});

  static final Map<FocusNode, TvRegionState> _regions = {};

  static TvRegionState? regionOf(FocusNode node) {
    for (final ancestor in node.ancestors) {
      final region = _regions[ancestor];
      if (region != null) return region;
    }
    return null;
  }

  static bool _ahead(Rect from, Rect to, TraversalDirection direction) =>
      switch (direction) {
        TraversalDirection.up => to.bottom <= from.top + 1,
        TraversalDirection.down => to.top >= from.bottom - 1,
        TraversalDirection.left => to.right <= from.left + 1,
        TraversalDirection.right => to.left >= from.right - 1,
      };

  static bool _vertical(TraversalDirection direction) =>
      direction == TraversalDirection.up ||
      direction == TraversalDirection.down;

  /// How far [value] lies outside [low]–[high]; zero inside.
  static double _outside(double value, double low, double high) =>
      value < low ? low - value : (value > high ? value - high : 0);

  static bool _overlapsAcross(Rect a, Rect b, TraversalDirection direction) =>
      _vertical(direction)
      ? a.left < b.right - 1 && b.left < a.right - 1
      : a.top < b.bottom - 1 && b.top < a.bottom - 1;

  /// Distance along [direction], then off its axis: a node in the same
  /// column beats a closer one off to the side.
  static double _score(Rect from, Rect to, TraversalDirection direction) {
    final vertical = _vertical(direction);
    final along = vertical
        ? (to.center.dy - from.center.dy).abs()
        : (to.center.dx - from.center.dx).abs();
    final across = vertical
        ? _outside(from.center.dx, to.left, to.right)
        : _outside(from.center.dy, to.top, to.bottom);
    return along + across * 3;
  }

  static FocusNode? _best(
    Iterable<FocusNode> nodes,
    Rect from,
    TraversalDirection direction,
  ) {
    FocusNode? best;
    var bestScore = double.infinity;
    for (final node in nodes) {
      if (!node.canRequestFocus || node.skipTraversal) continue;
      final rect = node.rect;
      if (!_ahead(from, rect, direction)) continue;
      final score = _score(from, rect, direction);
      if (score < bestScore) {
        bestScore = score;
        best = node;
      }
    }
    return best;
  }

  @override
  bool inDirection(FocusNode currentNode, TraversalDirection direction) {
    final scope = currentNode.nearestScope;
    final region = regionOf(currentNode);
    if (scope == null || region == null) {
      return super.inDirection(currentNode, direction);
    }
    final from = currentNode.rect;
    final inside = region._node.traversalDescendants.where(
      (node) => node != currentNode,
    );
    final near = _best(inside, from, direction);
    if (near != null) {
      _focus(near, direction);
      return true;
    }

    // At the region's edge: the nearest other region in this scope.
    final edge = region._node.rect;
    TvRegionState? next;
    var nextScore = double.infinity;
    for (final entry in _regions.entries) {
      final node = entry.key;
      if (entry.value == region || node.context == null) continue;
      if (node.nearestScope != scope) continue;
      // Not a region that holds this one, like a page around a shelf.
      if (currentNode.ancestors.contains(node)) continue;
      // Not a region inside this one either.
      if (node.ancestors.contains(region._node)) continue;
      if (!node.traversalDescendants.any((n) => n.canRequestFocus)) continue;
      if (!_ahead(edge, node.rect, direction) &&
          !_ahead(from, node.rect, direction)) {
        continue;
      }
      // Rows stack and columns sit side by side: up and down only reach a
      // region that shares some width, left and right one that shares some
      // height.
      if (!_overlapsAcross(edge, node.rect, direction)) continue;
      final score = _score(from, node.rect, direction);
      if (score < nextScore) {
        nextScore = score;
        next = entry.value;
      }
    }
    if (next == null) {
      // Nothing beside this region in the scope: let an enclosing region or
      // the default policy try (for example content that is not a region).
      final outer = _outerFallback(currentNode, region, direction);
      if (outer != null) {
        _focus(outer, direction);
        return true;
      }
      return false;
    }
    final target =
        next.remembered ??
        _nearestOnAxis(
          next._node.traversalDescendants.where((n) => n.canRequestFocus),
          from,
          direction,
        );
    if (target == null) return false;
    _focus(target, direction);
    return true;
  }

  /// A focusable outside [region] but in the same scope, ahead of the current
  /// node: a control that is not in a region, or one that belongs directly to
  /// a region enclosing this one (a page around a shelf).
  FocusNode? _outerFallback(
    FocusNode current,
    TvRegionState region,
    TraversalDirection direction,
  ) {
    final scope = current.nearestScope;
    if (scope == null) return null;
    final edge = region._node.rect;
    final enclosing = current.ancestors.toSet();
    final candidates = scope.traversalDescendants.where((node) {
      if (node.ancestors.contains(region._node) ||
          !node.canRequestFocus ||
          node.skipTraversal) {
        return false;
      }
      final owner = regionOf(node);
      return owner == null || enclosing.contains(owner._node);
    });
    return _best(candidates, edge, direction);
  }

  /// The element of a region in the same column (up/down) or row
  /// (left/right) as [from].
  static FocusNode? _nearestOnAxis(
    Iterable<FocusNode> nodes,
    Rect from,
    TraversalDirection direction,
  ) {
    FocusNode? best;
    var bestDistance = double.infinity;
    for (final node in nodes) {
      final rect = node.rect;
      final distance = _vertical(direction)
          ? _outside(from.center.dx, rect.left, rect.right) +
                (rect.center.dy - from.center.dy).abs() * .01
          : _outside(from.center.dy, rect.top, rect.bottom) +
                (rect.center.dx - from.center.dx).abs() * .01;
      if (distance < bestDistance) {
        bestDistance = distance;
        best = node;
      }
    }
    return best;
  }

  void _focus(FocusNode node, TraversalDirection direction) {
    requestFocusCallback(
      node,
      alignmentPolicy: switch (direction) {
        TraversalDirection.up || TraversalDirection.left =>
          ScrollPositionAlignmentPolicy.keepVisibleAtStart,
        TraversalDirection.down || TraversalDirection.right =>
          ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
      },
    );
  }
}
