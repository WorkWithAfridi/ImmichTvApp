import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/core/domain/entities/asset_summary.dart';
import 'package:immichtv/src/features/slideshow/domain/slideshow_page_loader.dart';
import 'package:immichtv/src/features/slideshow/presentation/slideshow_player_screen.dart';

void main() {
  testWidgets('loads another page and keeps advancing past the last asset', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    var loaderCalls = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: SlideshowPlayerScreen(
          assets: [_asset('a1', DateTime.utc(2026, 1, 1, 12))],
          accessToken: 'token',
          initialDurationSeconds: 1,
          hasMorePages: true,
          prefetchThreshold: 1,
          pageLoader: () async {
            loaderCalls++;
            return SlideshowPage(
              items: [_AssetForTest.a2, _AssetForTest.a3],
              hasMore: false,
            );
          },
        ),
      ),
    );
    await tester.pump();

    expect(find.text('January 1, 2026'), findsOneWidget);

    // Timer fires, the source is exhausted, so the next page is requested.
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    await tester.pump();

    expect(loaderCalls, 1);
    expect(find.text('February 2, 2025'), findsOneWidget);

    // The slideshow continues into the newly loaded page instead of wrapping.
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('March 3, 2024'), findsOneWidget);
  });

  testWidgets('wraps around only when there are no more pages', (tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(
      MaterialApp(
        home: SlideshowPlayerScreen(
          assets: [
            _asset('a1', DateTime.utc(2026, 1, 1, 12)),
            _asset('a2', DateTime.utc(2025, 2, 2, 12)),
          ],
          accessToken: 'token',
          initialDurationSeconds: 1,
        ),
      ),
    );
    await tester.pump();

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('February 2, 2025'), findsOneWidget);

    await tester.pump(const Duration(seconds: 1));
    expect(find.text('January 1, 2026'), findsOneWidget);
  });
}

class _AssetForTest {
  static final a2 = _asset('a2', DateTime.utc(2025, 2, 2, 12));
  static final a3 = _asset('a3', DateTime.utc(2024, 3, 3, 12));
}

AssetSummary _asset(String id, DateTime createdAt) {
  return AssetSummary(
    id: id,
    thumbnailUrls: ['https://example.test/$id/thumb'],
    displayUrls: ['https://example.test/$id/full'],
    type: 'IMAGE',
    createdAt: createdAt,
  );
}
