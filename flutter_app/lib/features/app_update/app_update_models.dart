class AndroidAppUpdateConfig {
  const AndroidAppUpdateConfig({
    this.minVersion,
    this.latestVersion,
    required this.storeUrl,
  });

  final String? minVersion;
  final String? latestVersion;
  final String storeUrl;

  factory AndroidAppUpdateConfig.fromJson(Map<String, dynamic>? json) {
    final map = json ?? const <String, dynamic>{};
    final min = (map['min_version'] as String?)?.trim();
    final latest = (map['latest_version'] as String?)?.trim();
    final store = (map['store_url'] as String?)?.trim();
    return AndroidAppUpdateConfig(
      minVersion: (min == null || min.isEmpty) ? null : min,
      latestVersion: (latest == null || latest.isEmpty) ? null : latest,
      storeUrl:
          (store == null || store.isEmpty)
              ? 'https://play.google.com/store/apps/details?id=com.codefest.clockme'
              : store,
    );
  }
}

class AppUpdateConfig {
  const AppUpdateConfig({required this.android});

  final AndroidAppUpdateConfig android;

  factory AppUpdateConfig.fromJson(Map<String, dynamic> json) {
    final android = json['android'];
    return AppUpdateConfig(
      android: AndroidAppUpdateConfig.fromJson(
        android is Map ? Map<String, dynamic>.from(android) : null,
      ),
    );
  }
}

enum AppUpdateDecision { none, force, softAvailable }
