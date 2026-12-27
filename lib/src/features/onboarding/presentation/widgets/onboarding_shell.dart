import 'package:flutter/material.dart';

import '../../../../core/design_system/foundations/app_colors.dart';
import '../../../../core/design_system/foundations/app_breakpoints.dart';
import '../../../../core/design_system/foundations/app_scale.dart';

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
    final mediaQuery = MediaQuery.of(context);

    return Scaffold(
      backgroundColor: AppColors.background,
      resizeToAvoidBottomInset: true,
      body: ColoredBox(
        color: AppColors.background,
        child: LayoutBuilder(
          builder: (context, viewportConstraints) {
            final viewportWidth = viewportConstraints.maxWidth;
            final isTvLayout = AppScale.of(context).isTvLayout;
            final horizontalPadding = isTvLayout
                ? 40.0
                : viewportWidth < AppBreakpoints.tablet
                ? 24.0
                : 32.0;
            final panelWidthFactor = isTvLayout
                ? viewportWidth < AppBreakpoints.tv
                      ? 0.72
                      : 0.42
                : viewportWidth < AppBreakpoints.tablet
                ? 0.94
                : 0.62;
            final panelMaxWidth = (viewportWidth * panelWidthFactor).clamp(
              360.0,
              760.0,
            );
            final panelPadding = (viewportWidth * (isTvLayout ? 0.018 : 0.03))
                .clamp(24.0, 36.0);
            final safeTop = isTvLayout ? 0.0 : mediaQuery.padding.top;
            final safeBottom = isTvLayout ? 0.0 : mediaQuery.padding.bottom;

            return Padding(
              padding: EdgeInsets.only(
                left: horizontalPadding + mediaQuery.padding.left,
                right: horizontalPadding + mediaQuery.padding.right,
                top: (isTvLayout ? 20.0 : 24.0) + safeTop,
                bottom: (isTvLayout ? 20.0 : 24.0) + safeBottom,
              ),
              child: Column(
                children: [
                  Expanded(
                    child: Center(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(maxWidth: panelMaxWidth),
                        child: Padding(
                          padding: EdgeInsets.all(panelPadding),
                          child: SingleChildScrollView(
                            controller: _scrollController,
                            child: Padding(
                              padding: EdgeInsets.only(
                                bottom: mediaQuery.viewInsets.bottom,
                              ),
                              child: widget.child,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
