import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/core/domain/entities/asset_summary.dart';
import 'package:immichtv/src/core/domain/entities/authenticated_session.dart';
import 'package:immichtv/src/core/domain/entities/media_page.dart';
import 'package:immichtv/src/core/domain/repositories/search_repository.dart';
import 'package:immichtv/src/core/domain/repositories/voice_input.dart';
import 'package:immichtv/src/features/home/presentation/home_screen.dart';
import 'package:immichtv/src/features/search/presentation/view_models/search_view_model.dart';

import '../../../support/tv_harness.dart';

void main() {
  group('SearchViewModel', () {
    test('searches once typing pauses, and an empty query resets', () async {
      final repo = _RecordingSearch();
      final vm = SearchViewModel(
        repo,
        demoSession(),
        debounce: const Duration(milliseconds: 20),
      );
      vm.queryChanged('b');
      vm.queryChanged('be');
      vm.queryChanged('beach');
      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(repo.queries, ['beach']);
      expect(vm.state.status, SearchStatus.success);
      expect(vm.state.recentQueries, ['beach']);

      vm.queryChanged('');
      expect(vm.state.status, SearchStatus.idle);
      expect(vm.state.results, isEmpty);
      await vm.close();
    });

    test('a slow older response never replaces newer results', () async {
      final repo = _RecordingSearch();
      final vm = SearchViewModel(repo, demoSession());
      repo.delays['slow'] = const Duration(milliseconds: 80);
      unawaited(vm.search('slow'));
      await vm.search('fast');
      await Future<void>.delayed(const Duration(milliseconds: 120));
      expect(vm.state.query, 'fast');
      expect(vm.state.results.single.id, 'fast-1');
      await vm.close();
    });

    test('switching mode reruns the query in that mode', () async {
      final repo = _RecordingSearch();
      final vm = SearchViewModel(repo, demoSession());
      await vm.search('IMG_1');
      vm.setMode(AssetSearchMode.fileName);
      await Future<void>.delayed(Duration.zero);
      expect(repo.modes, [AssetSearchMode.smart, AssetSearchMode.fileName]);
      await vm.close();
    });

    test('recent searches are unique, newest first and capped', () async {
      final vm = SearchViewModel(_RecordingSearch(), demoSession());
      for (final q in ['a', 'b', 'c', 'd', 'e', 'f', 'g', 'B']) {
        await vm.search(q);
      }
      expect(vm.state.recentQueries, ['B', 'g', 'f', 'e', 'd', 'c']);
      await vm.close();
    });

    test('voice search runs what was heard and ignores silence', () async {
      final repo = _RecordingSearch();
      final voice = _FakeVoice('  dogs  ');
      final vm = SearchViewModel(repo, demoSession(), voiceInput: voice);
      expect(await vm.searchByVoice(), isNull, reason: 'not checked yet');

      await vm.checkVoice();
      expect(vm.state.voiceAvailable, isTrue);
      expect(await vm.searchByVoice(), 'dogs');
      await Future<void>.delayed(Duration.zero);
      expect(repo.queries, ['dogs']);

      voice.heard = null;
      expect(await vm.searchByVoice(), isNull);
      expect(repo.queries, ['dogs']);
      await vm.close();
    });
  });

  testWidgets('Search is on the rail and finds photos typed on a keyboard', (
    tester,
  ) async {
    await pumpTv(
      tester,
      HomeScreen(session: demoSession()),
      providers: libraryProviders(),
    );
    await settle(tester);
    await press(tester, LogicalKeyboardKey.arrowLeft);
    expect(focusedLabel(), 'rail-home');
    await press(tester, LogicalKeyboardKey.arrowUp);
    expect(focusedLabel(), 'rail-search');
    await press(tester, LogicalKeyboardKey.enter);

    // Focus lands in the search input, and suggestions are offered.
    expect(focusedLabel(), anyOf('searchField', 'searchKeyboard'));
    expect(find.text('Beach'), findsOneWidget);

    // A Bluetooth keyboard types straight in; results follow the typing.
    for (final key in [
      LogicalKeyboardKey.keyV,
      LogicalKeyboardKey.keyI,
      LogicalKeyboardKey.keyD,
    ]) {
      await tester.sendKeyEvent(key);
    }
    await tester.pump(const Duration(milliseconds: 700));
    await settle(tester);
    expect(find.textContaining('for “vid”'), findsOneWidget);

    // Right from the keyboard reaches the results.
    await press(tester, LogicalKeyboardKey.arrowDown);
    for (var i = 0; i < 12; i++) {
      if (!(focusedLabel()?.startsWith('search') ?? true) &&
          focusedLabel() != null) {
        break;
      }
      await press(tester, LogicalKeyboardKey.arrowRight);
    }
    final focus = FocusManager.instance.primaryFocus!;
    expect(focus.rect.left, greaterThan(500));
    await endTv(tester);
  });

  group('voice search', () {
    testWidgets('has no mic button without a speech recognizer', (
      tester,
    ) async {
      await _openSearch(tester, const UnavailableVoiceInput());
      expect(find.byKey(const ValueKey('search-voice')), findsNothing);
      await endTv(tester);
    });

    testWidgets('the mic button searches for what was said', (tester) async {
      final voice = _FakeVoice('vid');
      await _openSearch(tester, voice);

      // Right from the search field reaches the mic.
      FocusManager.instance.rootScope.descendants
          .firstWhere((node) => node.debugLabel == 'searchField')
          .requestFocus();
      await settle(tester);
      await press(tester, LogicalKeyboardKey.arrowRight);
      await press(tester, LogicalKeyboardKey.enter);
      await settle(tester);

      expect(voice.listens, 1);
      expect(find.textContaining('for “vid”'), findsOneWidget);
      await endTv(tester);
    });

    testWidgets('the remote Search key opens Search and listens', (
      tester,
    ) async {
      final voice = _FakeVoice('vid');
      await pumpTv(
        tester,
        HomeScreen(session: demoSession()),
        providers: libraryProviders(voice: voice),
      );
      await settle(tester);
      expect(find.text('For you'), findsOneWidget);

      await press(tester, LogicalKeyboardKey.browserSearch);
      await settle(tester);

      expect(voice.listens, 1);
      expect(find.textContaining('for “vid”'), findsOneWidget);
      await endTv(tester);
    });

    testWidgets('cancelling leaves the query alone', (tester) async {
      final voice = _FakeVoice(null);
      await _openSearch(tester, voice);
      await tester.tap(find.byKey(const ValueKey('search-voice')));
      await settle(tester);

      expect(voice.listens, 1);
      expect(find.text('Beach'), findsOneWidget); // Still the suggestions.
      await endTv(tester);
    });
  });
}

Future<void> _openSearch(WidgetTester tester, VoiceInput voice) async {
  await pumpTv(
    tester,
    HomeScreen(session: demoSession()),
    providers: libraryProviders(voice: voice),
  );
  await settle(tester);
  await press(tester, LogicalKeyboardKey.arrowLeft);
  await press(tester, LogicalKeyboardKey.arrowUp);
  expect(focusedLabel(), 'rail-search');
  await press(tester, LogicalKeyboardKey.enter);
}

class _FakeVoice implements VoiceInput {
  _FakeVoice(this.heard);

  String? heard;
  var listens = 0;

  @override
  Future<bool> isAvailable() async => true;

  @override
  Future<String?> listen({String? prompt}) async {
    listens++;
    return heard;
  }
}

class _RecordingSearch implements SearchRepository {
  final queries = <String>[];
  final modes = <AssetSearchMode>[];
  final delays = <String, Duration>{};

  @override
  Future<MediaPage<AssetSummary>> searchAssets(
    AuthenticatedSession session, {
    required String query,
    AssetSearchMode mode = AssetSearchMode.smart,
    String? page,
    int pageSize = 60,
  }) async {
    queries.add(query);
    modes.add(mode);
    final delay = delays[query];
    if (delay != null) await Future<void>.delayed(delay);
    return MediaPage(
      items: [
        AssetSummary(
          id: '$query-1',
          thumbnailUrls: const [],
          displayUrls: const [],
          type: 'IMAGE',
          createdAt: DateTime(2024),
          requiresAuth: false,
        ),
      ],
    );
  }
}
