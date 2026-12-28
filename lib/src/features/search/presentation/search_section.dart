import '../../library/presentation/collection/asset_collection_screen.dart';
import '../../slideshow/presentation/start_slideshow.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/design_system/components/on_screen_keyboard/on_screen_keyboard.dart';
import '../../../core/design_system/components/zora_buttons.dart';
import '../../../core/design_system/components/zora_status_view.dart';
import '../../../core/design_system/foundations/zora_colors.dart';
import '../../../core/design_system/foundations/zora_layout.dart';
import '../../../core/design_system/foundations/zora_typography.dart';
import '../../../core/domain/entities/authenticated_session.dart';
import '../../../core/domain/repositories/search_repository.dart';
import '../../../core/domain/repositories/voice_input.dart';
import '../../../core/tv/tv_text_field_keys.dart';
import '../../../core/tv/tv_traversal_policy.dart';
import '../../library/presentation/widgets/asset_grid.dart';
import 'view_models/search_view_model.dart';

/// Ideas for a first smart search, shown until the user has searched.
const searchSuggestions = <String>[
  'Beach',
  'Sunset',
  'Snow',
  'Birthday',
  'Dog',
  'Mountains',
];

/// Remote keys that start voice search: the Search key and the assistant
/// key, on remotes and TVs that pass them to the app.
bool isVoiceSearchKey(LogicalKeyboardKey key) =>
    key == LogicalKeyboardKey.browserSearch ||
    key == LogicalKeyboardKey.launchAssistant ||
    key == LogicalKeyboardKey.speechInputToggle;

/// Asks Search to start listening, whether or not it is open yet. Home
/// raises one when the remote's Search key is pressed anywhere.
class VoiceSearchRequests extends ChangeNotifier {
  bool _pending = false;

  void request() {
    _pending = true;
    notifyListeners();
  }

  /// Claims the pending request, if any.
  bool take() {
    final pending = _pending;
    _pending = false;
    return pending;
  }
}

/// Library search: a keyboard on the left, results on the right.
///
/// Results update as the user types. A Bluetooth keyboard, the remote's
/// number keys and a paired phone type into the same field, and the mic
/// button (or the remote's Search key) hands off to the platform's speech
/// recognizer when the device has one.
class SearchSection extends StatefulWidget {
  const SearchSection({super.key, required this.session, this.voiceRequests});

  final AuthenticatedSession session;
  final VoiceSearchRequests? voiceRequests;

  @override
  State<SearchSection> createState() => _SearchSectionState();
}

class _SearchSectionState extends State<SearchSection> {
  late final TextEditingController _controller;
  final _fieldNode = FocusNode(debugLabel: 'searchField');
  final _keyboardNode = FocusNode(debugLabel: 'searchKeyboard');

  bool _voiceAvailable = false;
  bool _listening = false;

  SearchViewModel get _viewModel => context.read<SearchViewModel>();

  @override
  void initState() {
    super.initState();
    // Coming back to Search keeps the last query and its results.
    _controller = TextEditingController(
      text: context.read<SearchViewModel>().state.query,
    );
    widget.voiceRequests?.addListener(_onVoiceRequest);
    context.read<VoiceInput>().isAvailable().then((available) {
      if (!mounted) return;
      setState(() => _voiceAvailable = available);
      _onVoiceRequest();
    });
  }

  void _onVoiceRequest() {
    if (_voiceAvailable && (widget.voiceRequests?.take() ?? false)) {
      _listen();
    }
  }

  Future<void> _listen() async {
    if (!_voiceAvailable || _listening) return;
    _listening = true;
    try {
      final text = await context.read<VoiceInput>().listen(
        prompt: 'Describe the photos you want to find',
      );
      if (mounted && text != null) _searchFor(text);
    } finally {
      _listening = false;
    }
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!_voiceAvailable || !isVoiceSearchKey(event.logicalKey)) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent) _listen();
    return KeyEventResult.handled;
  }

  @override
  void dispose() {
    widget.voiceRequests?.removeListener(_onVoiceRequest);
    _controller.dispose();
    _fieldNode.dispose();
    _keyboardNode.dispose();
    super.dispose();
  }

  void _searchFor(String query) {
    _controller.value = TextEditingValue(
      text: query,
      selection: TextSelection.collapsed(offset: query.length),
    );
    _viewModel.search(query);
  }

  @override
  Widget build(BuildContext context) {
    final field = TvTextFieldKeys(
      focusNode: _fieldNode,
      readOnly: true,
      keyboardFocusNode: _keyboardNode,
      onSubmitted: () => _viewModel.search(_controller.text),
      child: TextField(
        controller: _controller,
        focusNode: _fieldNode,
        readOnly: true,
        showCursor: true,
        autocorrect: false,
        onChanged: _viewModel.queryChanged,
        decoration: const InputDecoration(
          prefixIcon: Icon(Icons.search_rounded),
          hintText: 'Search your photos',
        ),
      ),
    );
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: _onKey,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 432,
            child: TvRegion(
              debugLabel: 'search-input',
              primary: true,
              child: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Search', style: ZoraType.h1),
                    const SizedBox(height: Space.s12),
                    if (!_voiceAvailable)
                      field
                    else
                      Row(
                        children: [
                          Expanded(child: field),
                          const SizedBox(width: Space.s8),
                          ZoraIconButton(
                            key: const ValueKey('search-voice'),
                            icon: Icons.mic_none_rounded,
                            label: 'Search by voice',
                            // A label would squeeze the field while focused.
                            showLabelOnFocus: false,
                            onPressed: _listen,
                          ),
                        ],
                      ),
                    const SizedBox(height: Space.s8),
                    OnScreenKeyboard(
                      controller: _controller,
                      focusNode: _fieldNode,
                      firstKeyFocusNode: _keyboardNode,
                      doneLabel: 'Search',
                      wrapRows: false,
                      onChanged: _viewModel.queryChanged,
                      onDone: () => _viewModel.search(_controller.text),
                      padding: EdgeInsets.zero,
                      includeSafeAreaBottomPadding: false,
                    ),
                    const SizedBox(height: Space.s12),
                    const _ModeChips(),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: Space.s24),
          Expanded(
            child: TvRegion(
              debugLabel: 'search-results',
              child: _Results(session: widget.session, onSearch: _searchFor),
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeChips extends StatelessWidget {
  const _ModeChips();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SearchViewModel, SearchState>(
      buildWhen: (a, b) => a.mode != b.mode,
      builder: (context, state) {
        final viewModel = context.read<SearchViewModel>();
        if (!state.smartSearchAvailable) {
          return Text(
            'Searching file names. Turn on smart search in Immich to find '
            'photos by what is in them.',
            style: ZoraType.secondary.copyWith(color: ZoraColors.textSecondary),
          );
        }
        return Wrap(
          spacing: Space.s8,
          runSpacing: Space.s8,
          children: [
            ZoraChip(
              label: 'Smart search',
              icon: Icons.auto_awesome_outlined,
              selected: state.mode == AssetSearchMode.smart,
              onPressed: () => viewModel.setMode(AssetSearchMode.smart),
            ),
            ZoraChip(
              label: 'File name',
              icon: Icons.description_outlined,
              selected: state.mode == AssetSearchMode.fileName,
              onPressed: () => viewModel.setMode(AssetSearchMode.fileName),
            ),
          ],
        );
      },
    );
  }
}

class _Results extends StatelessWidget {
  const _Results({required this.session, required this.onSearch});

  final AuthenticatedSession session;
  final ValueChanged<String> onSearch;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SearchViewModel, SearchState>(
      builder: (context, state) {
        final viewModel = context.read<SearchViewModel>();
        return switch (state.status) {
          SearchStatus.idle => _IdleSuggestions(
            smart: state.mode == AssetSearchMode.smart,
            recent: state.recentQueries,
            onSearch: onSearch,
          ),
          SearchStatus.loading => const ZoraStatusView(
            kind: ZoraStatusKind.loading,
            title: 'Searching',
          ),
          SearchStatus.failure => ZoraStatusView(
            kind: ZoraStatusKind.error,
            title: 'Search failed',
            message: state.errorMessage,
            actionLabel: 'Try again',
            onAction: () => viewModel.search(state.query),
          ),
          SearchStatus.success when state.results.isEmpty => ZoraStatusView(
            kind: ZoraStatusKind.empty,
            title: 'No matches for “${state.query}”',
            message: state.mode == AssetSearchMode.smart
                ? 'Try other words, such as a place, an object or a season.'
                : 'No file name contains this text. Smart search finds '
                      'photos by what is in them.',
            actionLabel:
                state.mode == AssetSearchMode.fileName &&
                    state.smartSearchAvailable
                ? 'Use smart search'
                : null,
            onAction: () => viewModel.setMode(AssetSearchMode.smart),
          ),
          SearchStatus.success => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      state.hasMore
                          ? 'Results for “${state.query}”'
                          : '${state.results.length} '
                                '${state.results.length == 1 ? 'result' : 'results'} '
                                'for “${state.query}”',
                      style: ZoraType.h3,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (state.results.any((a) => !a.isVideo))
                    SectionActions(
                      onSlideshow: () => startSlideshow(
                        context,
                        assets: state.results,
                        session: session,
                        pageLoader: viewModel.fetchMoreForSlideshow,
                        hasMore: state.hasMore,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: Space.s12),
              Expanded(
                child: AssetGrid(
                  session: session,
                  assets: state.results,
                  storageKey: 'search-${state.mode.name}-${state.query}',
                  groupByDay: false,
                  columns: 3,
                  autofocusFirst: false,
                  hasMore: state.hasMore,
                  isLoadingMore: state.isLoadingMore,
                  onLoadMore: viewModel.loadMore,
                ),
              ),
            ],
          ),
        };
      },
    );
  }
}

class _IdleSuggestions extends StatelessWidget {
  const _IdleSuggestions({
    required this.smart,
    required this.recent,
    required this.onSearch,
  });

  final bool smart;
  final List<String> recent;
  final ValueChanged<String> onSearch;

  @override
  Widget build(BuildContext context) {
    Widget chips(List<String> queries, IconData icon) => Wrap(
      spacing: Space.s8,
      runSpacing: Space.s8,
      children: [
        for (final query in queries)
          ZoraChip(
            label: query,
            icon: icon,
            selected: false,
            onPressed: () => onSearch(query),
          ),
      ],
    );

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SizedBox(height: Space.s48),
          Text(
            smart ? 'Describe what you are looking for' : 'Search by file name',
            style: ZoraType.h2,
          ),
          const SizedBox(height: Space.s8),
          Text(
            smart
                ? 'Smart search finds photos by what is in them, such as '
                      '“beach at sunset” or “dog in snow”. Results appear '
                      'as you type.'
                : 'Type part of a file name, such as IMG_2041.',
            style: ZoraType.bodyLarge.copyWith(color: ZoraColors.textSecondary),
          ),
          if (recent.isNotEmpty) ...[
            const SizedBox(height: Space.s24),
            Text('Recent', style: ZoraType.label),
            const SizedBox(height: Space.s8),
            chips(recent, Icons.history_rounded),
          ],
          if (smart) ...[
            const SizedBox(height: Space.s24),
            Text('Try', style: ZoraType.label),
            const SizedBox(height: Space.s8),
            chips(searchSuggestions, Icons.search_rounded),
          ],
        ],
      ),
    );
  }
}
