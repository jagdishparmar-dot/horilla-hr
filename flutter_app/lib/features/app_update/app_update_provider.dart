import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/server_url_provider.dart';
import 'app_update_models.dart';
import 'app_update_repository.dart';
import 'play_in_app_update.dart';
import 'version_compare.dart';

class AppUpdateCheckResult {
  const AppUpdateCheckResult({
    required this.decision,
    required this.installedVersion,
    this.storeUrl =
        'https://play.google.com/store/apps/details?id=com.codefest.clockme',
    this.minVersion,
    this.playUpdateAvailable = false,
  });

  final AppUpdateDecision decision;
  final String installedVersion;
  final String storeUrl;
  final String? minVersion;
  final bool playUpdateAvailable;
}

/// Soft "Later" for this process only.
final appUpdateSoftSnoozedProvider = StateProvider<bool>((ref) => false);

final packageInfoProvider = FutureProvider<PackageInfo>((ref) {
  return PackageInfo.fromPlatform();
});

final appUpdateCheckProvider =
    FutureProvider.autoDispose<AppUpdateCheckResult?>((ref) async {
  if (kIsWeb || !Platform.isAndroid) return null;

  final server = ref.watch(serverUrlProvider);
  if (!server.isReady) return null;

  final info = await ref.watch(packageInfoProvider.future);
  final installed = info.version;
  final config = await ref.watch(appUpdateRepositoryProvider).fetchConfig();
  final android = config?.android;
  final storeUrl =
      android?.storeUrl ??
      'https://play.google.com/store/apps/details?id=com.codefest.clockme';
  final minVersion = android?.minVersion;

  if (minVersion != null && isVersionBelow(installed, minVersion)) {
    return AppUpdateCheckResult(
      decision: AppUpdateDecision.force,
      installedVersion: installed,
      storeUrl: storeUrl,
      minVersion: minVersion,
    );
  }

  final snoozed = ref.watch(appUpdateSoftSnoozedProvider);
  if (snoozed) {
    return AppUpdateCheckResult(
      decision: AppUpdateDecision.none,
      installedVersion: installed,
      storeUrl: storeUrl,
      minVersion: minVersion,
    );
  }

  final play = ref.watch(playInAppUpdateProvider);
  final playAvailable = await play.isUpdateAvailable();
  if (playAvailable) {
    return AppUpdateCheckResult(
      decision: AppUpdateDecision.softAvailable,
      installedVersion: installed,
      storeUrl: storeUrl,
      minVersion: minVersion,
      playUpdateAvailable: true,
    );
  }

  // Optional server hint when Play doesn't report (e.g. sideload).
  final latest = android?.latestVersion;
  if (latest != null && isVersionBelow(installed, latest)) {
    return AppUpdateCheckResult(
      decision: AppUpdateDecision.softAvailable,
      installedVersion: installed,
      storeUrl: storeUrl,
      minVersion: minVersion,
      playUpdateAvailable: false,
    );
  }

  return AppUpdateCheckResult(
    decision: AppUpdateDecision.none,
    installedVersion: installed,
    storeUrl: storeUrl,
    minVersion: minVersion,
  );
});

final playInAppUpdateProvider = Provider<PlayInAppUpdate>((ref) {
  return playInAppUpdate;
});
