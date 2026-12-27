import 'package:e_demand/app/generalImports.dart';
import 'package:flutter/widgets.dart';

enum AppUpdateKind { none, optional, force }

/// Compares the installed version with the one set in the admin panel, and
/// checks again whenever the app comes back from the background so a forced
/// update is not missed by people who never fully close the app.
class AppUpdateChecker {
  AppUpdateChecker._();

  static AppLifecycleListener? _listener;
  static DateTime? _lastCheck;
  static bool _forceShown = false;

  /// Reads "8.2.7", "8.2", "v8.2.7", " 8.2.7+12 " and the like. Anything that
  /// cannot be read gives 0.0.0, so a typo in the panel never blocks the app.
  static Version parseVersion(final String? raw) {
    final parts = RegExp(r'\d+')
        .allMatches((raw ?? '').split('+').first)
        .map((final m) => int.tryParse(m.group(0)!) ?? 0)
        .take(3)
        .toList();
    while (parts.length < 3) {
      parts.add(0);
    }
    return Version(parts[0], parts[1], parts[2]);
  }

  static Future<AppUpdateKind> evaluate(final AppSetting? setting) async {
    try {
      if (setting == null) return AppUpdateKind.none;
      final installed = parseVersion(
        (await PackageInfo.fromPlatform()).version,
      );
      final latest = parseVersion(
        Platform.isIOS
            ? setting.customerCurrentVersionIosApp
            : setting.customerCurrentVersionAndroidApp,
      );
      if (latest <= installed) return AppUpdateKind.none;
      return setting.customerCompulsaryUpdateForceUpdate?.toString().trim() ==
              '1'
          ? AppUpdateKind.force
          : AppUpdateKind.optional;
    } catch (_) {
      return AppUpdateKind.none;
    }
  }

  /// Starts the resume check (safe to call more than once).
  static void watchResume() {
    _listener ??= AppLifecycleListener(onResume: _onResume);
  }

  static Future<void> _onResume() async {
    if (_forceShown) return;
    final now = DateTime.now();
    if (_lastCheck != null &&
        now.difference(_lastCheck!) < const Duration(minutes: 5)) {
      return;
    }
    _lastCheck = now;
    try {
      final settings = await SettingRepository().getSystemSetting();
      if (await evaluate(settings.appSetting) != AppUpdateKind.force) return;
      final navigator = UiUtils.rootNavigatorKey.currentState;
      if (navigator == null || _forceShown) return;
      _forceShown = true;
      navigator.pushNamedAndRemoveUntil(
        appUpdateScreen,
        (final _) => false,
        arguments: {'isForceUpdate': true},
      );
    } catch (_) {
      // No connection or bad response: try again on a later resume.
    }
  }
}
