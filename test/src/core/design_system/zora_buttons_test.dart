import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/core/design_system/components/zora_buttons.dart';
import 'package:immichtv/src/core/design_system/components/zora_focus_frame.dart';
import 'package:immichtv/src/core/design_system/foundations/zora_layout.dart';

void main() {
  testWidgets('buttons, icon buttons and chips share one shape', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Center(
          child: Row(
            children: [
              ZoraButton(label: 'Slideshow', onPressed: () {}),
              ZoraIconButton(
                icon: Icons.arrow_back,
                label: 'Back',
                onPressed: () {},
              ),
              ZoraChip(label: 'Newest', selected: true, onPressed: () {}),
              ZoraChip(label: 'Oldest', selected: false, onPressed: () {}),
            ],
          ),
        ),
      ),
    );
    final surfaces = find.byType(ZoraControlSurface);
    expect(surfaces, findsNWidgets(4));
    for (var i = 0; i < 4; i++) {
      expect(
        tester.widget<ZoraControlSurface>(surfaces.at(i)).radius,
        Radii.control,
      );
      expect(tester.getSize(surfaces.at(i)).height, TvMetrics.controlHeight);
    }
  });
}
