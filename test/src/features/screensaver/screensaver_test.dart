import 'dart:async';
import 'dart:math';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/core/domain/entities/asset_sort_order.dart';
import 'package:immichtv/src/core/domain/entities/asset_summary.dart';
import 'package:immichtv/src/core/domain/entities/authenticated_session.dart';
import 'package:immichtv/src/core/domain/entities/media_page.dart';
import 'package:immichtv/src/core/domain/entities/memory_summary.dart';
import 'package:immichtv/src/core/domain/repositories/screensaver_preferences.dart';
import 'package:immichtv/src/features/library/domain/asset_grouping.dart';
import 'package:immichtv/src/features/home/presentation/home_screen.dart';
import 'package:immichtv/src/features/mock/data/mock_media_repository.dart';
import 'package:immichtv/src/features/screensaver/domain/screensaver_feed.dart';
import 'package:immichtv/src/features/screensaver/domain/system_screensaver_content.dart';
import 'package:immichtv/src/features/screensaver/presentation/screensaver_screen.dart';
import 'package:immichtv/src/features/screensaver/presentation/system_screensaver_app.dart';
import 'package:immichtv/src/core/design_system/components/immich_logo.dart';
import 'package:immichtv/src/core/design_system/components/ken_burns.dart';

import '../../../support/tv_harness.dart';

AssetSummary _asset(String id, {String type = 'IMAGE'}) => AssetSummary(
  id: id,
  thumbnailUrls: ['https://example.test/$id/thumb'],
  displayUrls: ['https://example.test/$id'],
  type: type,
  createdAt: DateTime(2025, 4, 28),
);

/// Demo library whose memories and favorites can be emptied.
class _Library extends MockMediaRepository {
  _Library({this.memories = const []});

  final List<AssetSummary> memories;

  @override
  Future<List<MemorySummary>> fetchMemories(
    AuthenticatedSession session,
  ) async => [
    if (memories.isNotEmpty)
      MemorySummary(
        id: 'm',
        title: '2025',
        subtitle: 'One year ago',
        memoryAt: DateTime(2025),
        assets: memories,
      ),
  ];

  @override
  Future<MediaPage<AssetSummary>> fetchFavoritesPage(
    AuthenticatedSession session, {
    AssetSortOrder sortOrder = AssetSortOrder.newestFirst,
    String? page,
    int pageSize = 30,
  }) async => const MediaPage(items: []);
}

void main() {
  group('ScreensaverFeed', () {
    test('uses only photos from the chosen source, without repeats', () async {
      final feed = ScreensaverFeed(
        _Library(
          memories: [
            _asset('a'),
            _asset('v', type: 'VIDEO'),
            _asset('a'),
          ],
        ),
        demoSession(),
        random: Random(1),
      );
      final photos = await feed.load(ScreensaverSource.memories);
      expect(photos.map((p) => p.id), ['a']);
    });

    test('falls back to the whole library when the source is empty', () async {
      final feed = ScreensaverFeed(_Library(), demoSession());
      final photos = await feed.load(ScreensaverSource.favorites);
      expect(photos, isNotEmpty);
      expect(photos.every((p) => !p.isVideo), isTrue);
    });
  });

  test('captions read like a date, a place and a clock', () {
    expect(formatLongDate(DateTime(2025, 4, 28, 12)), 'April 28, 2025');
    expect(formatClock(DateTime(2025, 1, 1, 7, 5)), '07:05');
    expect(formatDateAndTime(DateTime(2025, 6, 1, 6)), 'June 1, 2025 at 06:00');
    expect(
      placeLabel(
        AssetSummary(
          id: 'x',
          thumbnailUrls: const ['t'],
          displayUrls: const ['d'],
          type: 'IMAGE',
          createdAt: DateTime(2025),
          city: 'Kyoto',
          country: 'Japan',
        ),
      ),
      'Kyoto, Japan',
    );
    expect(placeLabel(_asset('y')), isNull);
  });

  testWidgets('starts when idle and any key returns to the same focus', (
    tester,
  ) async {
    final prefs = InMemoryScreensaverPreferences(
      const ScreensaverSettings(idleMinutes: 5),
    );
    await pumpTv(
      tester,
      HomeScreen(session: demoSession()),
      providers: libraryProviders(screensaver: prefs),
    );
    await settle(tester);
    expect(find.byType(ScreensaverScreen), findsNothing);

    // Activity pushes the start back.
    await tester.pump(const Duration(minutes: 4));
    await press(tester, LogicalKeyboardKey.arrowRight);
    final focusAfterMove = focusedLabel();
    await tester.pump(const Duration(minutes: 4));
    await settle(tester);
    expect(find.byType(ScreensaverScreen), findsNothing);

    await tester.pump(const Duration(minutes: 1, seconds: 1));
    await settle(tester);
    expect(find.byType(ScreensaverScreen), findsOneWidget);

    // OK wakes the TV and does nothing else: no photo opens.
    await press(tester, LogicalKeyboardKey.select);
    await settle(tester);
    expect(find.byType(ScreensaverScreen), findsNothing);
    expect(focusedLabel(), focusAfterMove);
    expect(find.byType(HomeScreen), findsOneWidget);

    // Back closes it too, and only it: focus stays in the content.
    await tester.pump(const Duration(minutes: 5, seconds: 1));
    await settle(tester);
    expect(find.byType(ScreensaverScreen), findsOneWidget);
    await press(tester, LogicalKeyboardKey.escape);
    await settle(tester);
    expect(find.byType(ScreensaverScreen), findsNothing);
    expect(focusedLabel(), focusAfterMove);
  });

  testWidgets('stays off when turned off in Settings', (tester) async {
    final prefs = InMemoryScreensaverPreferences(
      const ScreensaverSettings(idleMinutes: 0),
    );
    await pumpTv(
      tester,
      HomeScreen(session: demoSession()),
      providers: libraryProviders(screensaver: prefs),
    );
    await settle(tester);
    await tester.pump(const Duration(hours: 1));
    await settle(tester);
    expect(find.byType(ScreensaverScreen), findsNothing);
  });

  test('the system screensaver profile can be chosen and cleared', () {
    const settings = ScreensaverSettings();
    final chosen = settings.copyWith(systemProfileId: 'p1');
    expect(chosen.systemProfileId, 'p1');
    expect(chosen.copyWith(idleMinutes: 5).systemProfileId, 'p1');
    expect(chosen.copyWith(clearSystemProfile: true).systemProfileId, isNull);
  });

  testWidgets('system screensaver shows the clock until photos load', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1920, 1080);
    tester.view.devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final content = Completer<SystemScreensaverContent?>();
    await tester.pumpWidget(SystemScreensaverApp(loader: () => content.future));
    await tester.pump();
    expect(find.byType(ImmichLogo), findsOneWidget);
    expect(find.byType(KenBurns), findsNothing);

    content.complete(
      SystemScreensaverContent(
        session: demoSession(),
        photos: [_asset('a'), _asset('b')],
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(ImmichLogo), findsNothing);
    expect(find.byType(KenBurns), findsOneWidget);
  });

  testWidgets('system screensaver stays a clock without a usable profile', (
    tester,
  ) async {
    await tester.pumpWidget(SystemScreensaverApp(loader: () async => null));
    await tester.pump(const Duration(seconds: 2));
    expect(find.byType(ImmichLogo), findsOneWidget);
  });
}
