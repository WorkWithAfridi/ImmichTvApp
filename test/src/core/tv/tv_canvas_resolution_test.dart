import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/core/design_system/foundations/zora_layout.dart';
import 'package:immichtv/src/core/design_system/theme/zora_theme.dart';
import 'package:immichtv/src/core/tv/tv_canvas.dart';
import 'package:immichtv/src/core/tv/tv_key_map.dart';
import 'package:immichtv/src/features/home/presentation/home_screen.dart';

import '../../../support/tv_harness.dart';

/// The same Home layout must appear at every TV resolution and density:
/// the TV canvas width, no layout errors, and the rail in the same place
/// relative to the screen.
void main() {
  const displays = <String, (Size, double)>{
    '720p (tvdpi)': (Size(1280, 720), 1.3333),
    '1080p (xhdpi)': (Size(1920, 1080), 2),
    '4K (xxxhdpi)': (Size(3840, 2160), 4),
    '4K reporting 1080p density': (Size(3840, 2160), 2),
  };

  final railFractions = <String, double>{};

  for (final MapEntry(key: name, value: (physical, dpr)) in displays.entries) {
    testWidgets('Home lays out on the TV canvas at $name', (tester) async {
      tester.view.physicalSize = physical;
      tester.view.devicePixelRatio = dpr;
      addTearDown(tester.view.reset);

      late Size canvasSize;
      await tester.pumpWidget(
        MultiRepositoryProvider(
          providers: libraryProviders(),
          child: MaterialApp(
            theme: ZoraTheme.dark(),
            builder: (context, child) =>
                TvCanvas(child: TvKeyMap(child: child!)),
            home: Builder(
              builder: (context) {
                canvasSize = MediaQuery.sizeOf(context);
                return HomeScreen(session: demoSession());
              },
            ),
          ),
        ),
      );
      await settle(tester);

      expect(tester.takeException(), isNull);
      expect(canvasSize.width, closeTo(TvMetrics.canvasWidth, 0.5));

      final rail = FocusManager.instance.rootScope.descendants.firstWhere(
        (node) => node.debugLabel == 'rail-timeline',
      );
      final windowWidth = physical.width / dpr;
      railFractions[name] = rail.rect.center.dx / windowWidth;
      for (final fraction in railFractions.values) {
        expect(railFractions[name], closeTo(fraction, 0.002));
      }
      await endTv(tester);
    });
  }
}
