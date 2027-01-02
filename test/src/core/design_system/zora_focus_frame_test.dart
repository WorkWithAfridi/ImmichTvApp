import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/core/design_system/components/zora_focus_frame.dart';

void main() {
  testWidgets('the focus halo does not darken the focused content', (
    tester,
  ) async {
    const white = Color(0xFFFFFFFF);
    debugDisableShadows = false;
    try {
      await tester.pumpWidget(
        const Directionality(
          textDirection: TextDirection.ltr,
          child: Center(
            child: RepaintBoundary(
              child: SizedBox.square(
                dimension: 100,
                child: ZoraFocusFrame(
                  focused: true,
                  scale: 1,
                  child: ColoredBox(color: white),
                ),
              ),
            ),
          ),
        ),
      );
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find
            .ancestor(
              of: find.byType(ZoraFocusFrame),
              matching: find.byType(RepaintBoundary),
            )
            .first,
      );
      final pixels = await tester.runAsync(() async {
        final image = await boundary.toImage();
        return image.toByteData(format: ui.ImageByteFormat.rawRgba);
      });
      for (final x in [4, 50, 95]) {
        expect(pixels!.getUint8((50 * 100 + x) * 4), 255, reason: 'x = $x');
      }
    } finally {
      debugDisableShadows = true;
    }
  });
}
