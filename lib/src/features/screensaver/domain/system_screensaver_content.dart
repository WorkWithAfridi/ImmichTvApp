import '../../../core/domain/entities/asset_summary.dart';
import '../../../core/domain/entities/authenticated_session.dart';

/// What the system screensaver shows: photos and the session that loads them.
class SystemScreensaverContent {
  const SystemScreensaverContent({required this.session, required this.photos});

  final AuthenticatedSession session;
  final List<AssetSummary> photos;
}

typedef SystemScreensaverLoader = Future<SystemScreensaverContent?> Function();
