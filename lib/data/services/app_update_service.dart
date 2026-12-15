import 'package:flutter/foundation.dart';
import 'package:in_app_update/in_app_update.dart';

class AppUpdateService {
  static Future<bool> checkForUpdate() async {
    // Google Play In-App Updates works only on Android.
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      return true;
    }

    AppUpdateInfo info;

    // Check Play Store for a newer version.
    try {
      info = await InAppUpdate.checkForUpdate();
    } catch (e) {
      debugPrint('Update check failed: $e');
      // Do not block users if Play Store cannot be reached.
      return true;
    }

    final hasUpdate =
        info.updateAvailability == UpdateAvailability.updateAvailable ||
        info.updateAvailability ==
            UpdateAvailability.developerTriggeredUpdateInProgress;

    if (!hasUpdate) {
      return true;
    }

    // Start mandatory full-screen update.
    try {
      if (!info.immediateUpdateAllowed) {
        debugPrint('Immediate update is not currently allowed.');
        return false;
      }

      final result = await InAppUpdate.performImmediateUpdate();

      return result == AppUpdateResult.success;
    } catch (e) {
      debugPrint('Mandatory update failed: $e');
      return false;
    }
  }
}
