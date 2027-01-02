import 'package:flutter_test/flutter_test.dart';
import 'package:immichtv/src/features/home/domain/home_settings.dart';
import 'package:immichtv/src/platform/storage/platform_home_preferences.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  const preferences = PlatformHomePreferences();

  test('keeps each profile\'s choices apart', () async {
    SharedPreferences.setMockInitialValues({});
    const settings = HomeSettings(hiddenPeople: {'avery'});
    await preferences.save('one', settings);
    expect(await preferences.load('one'), settings);
    expect(await preferences.load('two'), const HomeSettings());
  });

  test('does not pass unreadable choices off as none', () async {
    SharedPreferences.setMockInitialValues({'immichtv.home.one': '{broken'});
    await expectLater(preferences.load('one'), throwsFormatException);
  });
}
