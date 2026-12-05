import 'package:flutter/foundation.dart';
import 'package:shorebird_code_push/shorebird_code_push.dart';

enum OtaCheckResult {
  upToDate,
  restartRequired,
  unavailable,
}

/// Thin safe wrapper around [ShorebirdUpdater] for silent zero-install OTA
/// Dart patches on Shorebird-built release APKs.
class OtaPatchService {
  const OtaPatchService._();

  static ShorebirdUpdater? _createUpdater() {
    if (kIsWeb || kDebugMode) return null;
    try {
      final updater = ShorebirdUpdater();
      return updater.isAvailable ? updater : null;
    } catch (_) {
      return null;
    }
  }

  static Future<int?> readCurrentPatchNumber() async {
    final updater = _createUpdater();
    if (updater == null) return null;
    try {
      final patch = await updater.readCurrentPatch();
      return patch?.number;
    } catch (_) {
      return null;
    }
  }

  static Future<OtaCheckResult> checkAndDownloadPatch() async {
    final updater = _createUpdater();
    if (updater == null) return OtaCheckResult.unavailable;

    try {
      final status = await updater.checkForUpdate();
      if (status == UpdateStatus.restartRequired) {
        return OtaCheckResult.restartRequired;
      }
      if (status == UpdateStatus.outdated) {
        await updater.update();
        final postStatus = await updater.checkForUpdate();
        return postStatus == UpdateStatus.restartRequired
            ? OtaCheckResult.restartRequired
            : OtaCheckResult.upToDate;
      }
      if (status == UpdateStatus.upToDate) {
        return OtaCheckResult.upToDate;
      }
      return OtaCheckResult.unavailable;
    } catch (_) {
      return OtaCheckResult.unavailable;
    }
  }
}
