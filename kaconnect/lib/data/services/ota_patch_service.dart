import 'dart:async';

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
        // If Shorebird's automatic background updater already held the update
        // lock, wait briefly for it to finish installing the patch.
        for (var attempt = 0; attempt < 10; attempt++) {
          final postStatus = await updater.checkForUpdate();
          if (postStatus == UpdateStatus.restartRequired) {
            return OtaCheckResult.restartRequired;
          }
          if (postStatus == UpdateStatus.upToDate) {
            return OtaCheckResult.upToDate;
          }
          await Future<void>.delayed(const Duration(milliseconds: 1500));
        }
        return OtaCheckResult.upToDate;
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
