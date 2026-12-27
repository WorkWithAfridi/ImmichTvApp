import 'package:flutter/material.dart';

import '../../../../core/design_system/foundations/zora_colors.dart';
import '../../../../core/design_system/foundations/zora_layout.dart';

class OnboardingShell extends StatefulWidget {
  const OnboardingShell({super.key, required this.child});

  final Widget child;

  @override
  State<OnboardingShell> createState() => _OnboardingShellState();
}

class _OnboardingShellState extends State<OnboardingShell> {
  final _scrollController = ScrollController();
  double _lastKeyboardInset = 0;

  @override
  void initState() {
    super.initState();
    FocusManager.instance.addListener(_handleFocusChange);
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_handleFocusChange);
    _scrollController.dispose();
    super.dispose();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final keyboardInset = MediaQuery.viewInsetsOf(context).bottom;
    if (keyboardInset != _lastKeyboardInset) {
      _lastKeyboardInset = keyboardInset;
      if (keyboardInset > 0) {
        _scrollFocusedFieldIntoView();
      }
    }
  }

  void _handleFocusChange() {
    if (mounted && MediaQuery.viewInsetsOf(context).bottom > 0) {
      _scrollFocusedFieldIntoView();
    }
  }

  void _scrollFocusedFieldIntoView() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || MediaQuery.viewInsetsOf(context).bottom == 0) return;
      final focusedContext = FocusManager.instance.primaryFocus?.context;
      if (focusedContext == null) return;
      Scrollable.ensureVisible(
        focusedContext,
        alignment: 0.08,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.viewInsetsOf(context);
    return Scaffold(
      backgroundColor: ZoraColors.canvas,
      resizeToAvoidBottomInset: true,
      body: Padding(
        padding: TvMetrics.safe,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: SingleChildScrollView(
              controller: _scrollController,
              clipBehavior: Clip.none,
              padding: EdgeInsets.only(
                top: Space.s12,
                bottom: Space.s12 + viewInsets.bottom,
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}
