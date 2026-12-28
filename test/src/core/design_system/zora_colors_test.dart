import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/core/design_system/foundations/zora_colors.dart';
import 'package:immichtv/src/core/design_system/tokens/studio_tokens.dart';

void main() {
  test('ZoraColors mirrors the generated dark ZORA palette', () {
    const p = StudioPalette.dark;
    final pairs = {
      'canvas': (ZoraColors.canvas, p.canvas),
      'surface': (ZoraColors.surface, p.surface),
      'surfaceRaised': (ZoraColors.surfaceRaised, p.surfaceRaised),
      'surfaceSubtle': (ZoraColors.surfaceSubtle, p.surfaceSubtle),
      'surfaceStrong': (ZoraColors.surfaceStrong, p.surfaceStrong),
      'text': (ZoraColors.text, p.text),
      'textSecondary': (ZoraColors.textSecondary, p.textSecondary),
      'textMuted': (ZoraColors.textMuted, p.textMuted),
      'textDisabled': (ZoraColors.textDisabled, p.textDisabled),
      'borderSubtle': (ZoraColors.borderSubtle, p.borderSubtle),
      'borderStrong': (ZoraColors.borderStrong, p.borderStrong),
      'primary': (ZoraColors.primary, p.primary),
      'onPrimary': (ZoraColors.onPrimary, p.onPrimary),
      'focus': (ZoraColors.focus, p.focus),
      'selection': (ZoraColors.selection, p.selection),
      'scrim': (ZoraColors.scrim, p.scrim),
      'onMedia': (ZoraColors.onMedia, p.onMedia),
      'skeleton': (ZoraColors.skeleton, p.skeleton),
      'negativeText': (ZoraColors.negativeText, p.negativeText),
      'positiveText': (ZoraColors.positiveText, p.positiveText),
      'warningText': (ZoraColors.warningText, p.warningText),
    };
    for (final entry in pairs.entries) {
      expect(
        entry.value.$1.toARGB32(),
        entry.value.$2.toARGB32(),
        reason: '${entry.key} drifted from tokens.json',
      );
    }
  });
}
