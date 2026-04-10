import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import 'package:doorsy/app_constants.dart';
import 'package:doorsy/app_logger.dart';

import 'app_update_info.dart';

class AppUpdateService {
  AppUpdateService._();

  static Future<AppUpdateInfo?> checkForUpdate() async {
    try {
      final packageInfo = await PackageInfo.fromPlatform();
      final currentVersion = packageInfo.version.trim();

      final response = await Supabase.instance.client
          .from('flags')
          .select('flag, flag_value')
          .inFilter('flag', [
            'latest_app_version',
            'force_update',
            'play_store_url',
          ]);

      final rows = List<Map<String, dynamic>>.from(response);
      final flags = <String, dynamic>{};
      for (final row in rows) {
        final key = (row['flag'] ?? '').toString().trim().toLowerCase();
        if (key.isNotEmpty) {
          flags[key] = row['flag_value'];
        }
      }

      final latestVersion = (flags['latest_app_version'] ?? '')
          .toString()
          .trim();

      if (latestVersion.isEmpty) {
        return null;
      }

      final storeUrl = (flags['play_store_url'] ?? AppConstants.playStoreUrl)
          .toString()
          .trim();
      final forceUpdateRaw = flags['force_update'];
      final isForceUpdate = forceUpdateRaw is bool
          ? forceUpdateRaw
          : forceUpdateRaw.toString().trim().toLowerCase() == 'true';
      final isUpdateAvailable = _compareVersions(
            latestVersion,
            currentVersion,
          ) >
          0;

      return AppUpdateInfo(
        isUpdateAvailable: isUpdateAvailable,
        isForceUpdate: isForceUpdate,
        currentVersion: currentVersion,
        latestVersion: latestVersion,
        storeUrl: storeUrl,
      );
    } catch (error) {
      AppLogger.log('App update check failed: $error');
      return null;
    }
  }

  static int _compareVersions(String left, String right) {
    final leftParts = left.split('.').map(_safeInt).toList(growable: false);
    final rightParts = right.split('.').map(_safeInt).toList(growable: false);
    final maxLength = leftParts.length > rightParts.length
        ? leftParts.length
        : rightParts.length;

    for (var index = 0; index < maxLength; index++) {
      final leftValue = index < leftParts.length ? leftParts[index] : 0;
      final rightValue = index < rightParts.length ? rightParts[index] : 0;
      if (leftValue != rightValue) {
        return leftValue.compareTo(rightValue);
      }
    }

    return 0;
  }

  static int _safeInt(String value) {
    return int.tryParse(value.trim()) ?? 0;
  }
}
