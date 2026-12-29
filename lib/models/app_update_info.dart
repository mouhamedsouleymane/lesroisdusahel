class AppUpdateInfo {
  final bool hasUpdate;
  final bool forceUpdate;
  final String latestVersion;
  final int latestBuild;
  final String minSupportedVersion;
  final String apkUrl;
  final String changelog;
  final String releaseDate;

  AppUpdateInfo({
    required this.hasUpdate,
    required this.forceUpdate,
    required this.latestVersion,
    required this.latestBuild,
    required this.minSupportedVersion,
    required this.apkUrl,
    required this.changelog,
    required this.releaseDate,
  });

  factory AppUpdateInfo.fromJson(Map<String, dynamic> json) {
    return AppUpdateInfo(
      hasUpdate: json['has_update'] == true,
      forceUpdate: json['force_update'] == true,
      latestVersion: json['latest_version']?.toString() ?? '1.0.0',
      latestBuild: int.tryParse(json['latest_build']?.toString() ?? '0') ?? 0,
      minSupportedVersion: json['min_supported_version']?.toString() ?? '1.0.0',
      apkUrl: json['apk_url']?.toString() ?? '',
      changelog: json['changelog']?.toString() ?? 'Améliorations et corrections générales.',
      releaseDate: json['release_date']?.toString() ?? '',
    );
  }
}
