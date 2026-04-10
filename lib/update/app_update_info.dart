class AppUpdateInfo {
  const AppUpdateInfo({
    required this.isUpdateAvailable,
    required this.isForceUpdate,
    required this.currentVersion,
    required this.latestVersion,
    required this.storeUrl,
  });

  final bool isUpdateAvailable;
  final bool isForceUpdate;
  final String currentVersion;
  final String latestVersion;
  final String storeUrl;
}
