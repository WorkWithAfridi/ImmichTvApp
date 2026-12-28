import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../../../core/design_system/components/zora_buttons.dart';
import '../../../core/design_system/components/zora_status_view.dart';
import '../../../core/design_system/foundations/zora_colors.dart';
import '../../../core/design_system/foundations/zora_layout.dart';
import '../../../core/domain/repositories/sso_repository.dart';

/// The server's single sign-on page in an in-app browser. It closes with the
/// provider's callback address once sign-in finishes, or with null when the
/// viewer backs out. Nothing here reads or keeps passwords; the page talks to
/// the identity provider directly.
class SsoSignInScreen extends StatefulWidget {
  const SsoSignInScreen({super.key, required this.attempt, this.title});

  /// Where an in-app browser exists: Android (including Android TV) and iOS.
  static bool get isSupported =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS);

  static Future<Uri?> open(
    BuildContext context,
    SsoAttempt attempt, {
    String? title,
  }) {
    return Navigator.of(context).push<Uri>(
      MaterialPageRoute(
        builder: (_) => SsoSignInScreen(attempt: attempt, title: title),
      ),
    );
  }

  final SsoAttempt attempt;
  final String? title;

  @override
  State<SsoSignInScreen> createState() => _SsoSignInScreenState();
}

class _SsoSignInScreenState extends State<SsoSignInScreen> {
  /// Moves Android focus into the page; see MainActivity.focusWebView.
  static const _pageChannel = MethodChannel('immichtv/web_page');

  late final WebViewController _controller;

  /// Holds Flutter focus while the page is up and lets every key through to
  /// the page: arrows and OK move between its fields, the system keyboard
  /// types into them, and Back still reaches PopScope through the activity.
  late final _pageFocus = FocusNode(
    debugLabel: 'ssoPage',
    onKeyEvent: (_, _) => KeyEventResult.skipRemainingHandlers,
  );
  bool _loading = true;
  bool _finished = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _controller = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(ZoraColors.canvas)
      ..setNavigationDelegate(
        NavigationDelegate(
          onNavigationRequest: (request) {
            final uri = Uri.tryParse(request.url);
            if (uri != null && _isCallback(uri)) {
              _finish(uri);
              return NavigationDecision.prevent;
            }
            return NavigationDecision.navigate;
          },
          // Some redirects to the app address skip onNavigationRequest; they
          // surface here as a page change or an unknown-scheme error.
          onUrlChange: (change) => _checkUrl(change.url),
          onPageStarted: _checkUrl,
          onPageFinished: (_) {
            if (mounted) setState(() => _loading = false);
            _focusPage();
          },
          onWebResourceError: (error) {
            if (_checkUrl(error.url)) return;
            if (error.isForMainFrame == false || !mounted) return;
            setState(() {
              _loading = false;
              _error = error.description.isEmpty
                  ? "The sign-in page didn't load."
                  : error.description;
            });
          },
        ),
      );
    _load();
  }

  @override
  void dispose() {
    _pageFocus.dispose();
    super.dispose();
  }

  void _load() {
    setState(() {
      _loading = true;
      _error = null;
    });
    _controller.loadRequest(widget.attempt.authorizeUrl);
  }

  bool _isCallback(Uri uri) => widget.attempt.isCallback(uri);

  bool _checkUrl(String? url) {
    final uri = url == null ? null : Uri.tryParse(url);
    if (uri == null || !_isCallback(uri)) return false;
    _finish(uri);
    return true;
  }

  void _finish(Uri? callback) {
    if (_finished || !mounted) return;
    _finished = true;
    Navigator.of(context).pop(callback);
  }

  /// Hands focus to the page so the remote's arrows and the keyboard reach
  /// its fields.
  Future<void> _focusPage() async {
    if (!mounted || _error != null) return;
    _pageFocus.requestFocus();
    if (defaultTargetPlatform != TargetPlatform.android) return;
    try {
      await _pageChannel.invokeMethod<bool>('focus');
    } on PlatformException {
      // Pointer and touch still reach the page.
    } on MissingPluginException {
      // Same.
    }
  }

  Future<void> _handleBack() async {
    if (await _controller.canGoBack()) {
      await _controller.goBack();
      return;
    }
    _finish(null);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final host = widget.attempt.authorizeUrl.host;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _handleBack();
      },
      child: Scaffold(
        backgroundColor: ZoraColors.canvas,
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Space.s24,
                  Space.s16,
                  Space.s24,
                  Space.s12,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.title ?? 'Sign in with SSO',
                            style: theme.textTheme.titleMedium,
                          ),
                          const SizedBox(height: Space.s4),
                          Text(
                            '$host · Back closes this page',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: ZoraColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    ZoraButton(
                      label: 'Cancel',
                      icon: Icons.close_rounded,
                      onPressed: () => _finish(null),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Stack(
                  children: [
                    // Stays mounted so "Try again" reuses the same browser.
                    Positioned.fill(
                      child: Focus(
                        focusNode: _pageFocus,
                        child: WebViewWidget(controller: _controller),
                      ),
                    ),
                    if (_loading)
                      const Align(
                        alignment: Alignment.topCenter,
                        child: LinearProgressIndicator(
                          minHeight: 2,
                          color: ZoraColors.text,
                          backgroundColor: Colors.transparent,
                        ),
                      ),
                    if (_error case final error?)
                      Positioned.fill(
                        child: ColoredBox(
                          color: ZoraColors.canvas,
                          child: ZoraStatusView(
                            kind: ZoraStatusKind.error,
                            title: "The sign-in page didn't load",
                            message: error,
                            actionLabel: 'Try again',
                            onAction: _load,
                            secondaryActionLabel: 'Cancel',
                            onSecondaryAction: () => _finish(null),
                            autofocusAction: true,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
