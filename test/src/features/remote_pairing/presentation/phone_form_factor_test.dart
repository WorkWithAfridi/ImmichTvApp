import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'dart:ui' show Size;
import 'package:immichtv/src/features/remote_pairing/presentation/phone_form_factor.dart';

void main() {
  group('isPhoneFormFactor', () {
    test(
      'recognizes compact Android and iOS viewports in either orientation',
      () {
        expect(
          isPhoneFormFactor(
            const Size(390, 844),
            platform: TargetPlatform.android,
          ),
          isTrue,
        );
        expect(
          isPhoneFormFactor(const Size(844, 390), platform: TargetPlatform.iOS),
          isTrue,
        );
      },
    );

    test('does not expose phone mode on tablet and TV sized layouts', () {
      expect(
        isPhoneFormFactor(
          const Size(800, 1280),
          platform: TargetPlatform.android,
        ),
        isFalse,
      );
      expect(
        isPhoneFormFactor(
          const Size(1920, 1080),
          platform: TargetPlatform.android,
        ),
        isFalse,
      );
    });

    test('does not expose phone mode on desktop or web', () {
      expect(
        isPhoneFormFactor(const Size(390, 844), platform: TargetPlatform.macOS),
        isFalse,
      );
      expect(
        isPhoneFormFactor(
          const Size(390, 844),
          platform: TargetPlatform.iOS,
          isWeb: true,
        ),
        isFalse,
      );
    });
  });
}
