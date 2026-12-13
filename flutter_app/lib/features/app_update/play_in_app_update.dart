import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:in_app_update/in_app_update.dart';

/// Thin wrapper so tests can stub Play In-App Updates.
class PlayInAppUpdate {
  const PlayInAppUpdate();

  Future<AppUpdateInfo?> check() async {
    if (kIsWeb || !Platform.isAndroid) return null;
    try {
      return await InAppUpdate.checkForUpdate();
    } catch (_) {
      return null;
    }
  }

  Future<bool> isUpdateAvailable() async {
    final info = await check();
    return info?.updateAvailability == UpdateAvailability.updateAvailable;
  }

  /// Starts a flexible update and completes install when the download finishes.
  Future<bool> startFlexibleUpdate() async {
    if (kIsWeb || !Platform.isAndroid) return false;
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability != UpdateAvailability.updateAvailable) {
        return false;
      }
      if (!info.flexibleUpdateAllowed) return false;
      final result = await InAppUpdate.startFlexibleUpdate();
      if (result != AppUpdateResult.success) return false;
      await InAppUpdate.completeFlexibleUpdate();
      return true;
    } catch (_) {
      return false;
    }
  }
}

final playInAppUpdate = PlayInAppUpdate();
