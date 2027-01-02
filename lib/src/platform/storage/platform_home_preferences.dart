import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../../features/home/domain/home_settings.dart';

class PlatformHomePreferences implements HomePreferences {
  const PlatformHomePreferences();

  static String _key(String userId) => 'immichtv.home.$userId';

  /// Throws when stored choices exist but can't be read: showing Home as if
  /// nothing were hidden would be worse than not showing it.
  @override
  Future<HomeSettings> load(String userId) async {
    final prefs = await SharedPreferences.getInstance();
    final stored = prefs.getString(_key(userId));
    if (stored == null) return const HomeSettings();
    return HomeSettings.fromJson(
      Map<String, dynamic>.from(jsonDecode(stored) as Map),
    );
  }

  @override
  Future<void> save(String userId, HomeSettings settings) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_key(userId), jsonEncode(settings.toJson()));
  }
}
