import 'package:e_demand/app/generalImports.dart';
import 'package:quick_actions/quick_actions.dart';

class AppQuickActions {
  final QuickActions quickActions = const QuickActions();

  static void initAppQuickActions() {
    AppQuickActions().quickActions.initialize((final String shortcutType) {
      if (shortcutType == 'explore') {
        UiUtils
                .bottomNavigationBarGlobalKey
                .currentState
                ?.selectedIndexOfBottomNavigationBar
                .value =
            0;
      } else if (shortcutType == 'booking') {
        UiUtils
                .bottomNavigationBarGlobalKey
                .currentState
                ?.selectedIndexOfBottomNavigationBar
                .value =
            1;
      } else if (shortcutType == 'category') {
        UiUtils
                .bottomNavigationBarGlobalKey
                .currentState
                ?.selectedIndexOfBottomNavigationBar
                .value =
            2;
      } else {
        UiUtils
                .bottomNavigationBarGlobalKey
                .currentState
                ?.selectedIndexOfBottomNavigationBar
                .value =
            4;
      }
    });
  }

  /// Shortcut title in the chosen language. There is no BuildContext here, so
  /// the stored language file is read. English keeps its own short titles.
  static String _title(final String key, final String en, final String ar) {
    if (!Hive.isBoxOpen(HiveRepository.languageBoxKey) ||
        !AppLocalization.isArabicLanguageCode(
          HiveRepository.getCurrentLanguage()?.languageCode ?? '',
        )) {
      return en;
    }
    final Object? data = HiveRepository.getLanguageJsonData();
    final String value = data is Map ? '${data[key] ?? ''}'.trim() : '';
    return RegExp('[\u0600-\u06FF]').hasMatch(value) ? value : ar;
  }

  /// Call again after the language changes, so the titles follow it.
  static void createAppQuickActions() {
    AppQuickActions().quickActions.setShortcutItems(<ShortcutItem>[
      ShortcutItem(
        type: 'profile',
        localizedTitle: _title('profile', 'Profile', 'حسابي'),
        icon: 'profile',
      ),
      ShortcutItem(
        type: 'category',
        localizedTitle: _title('categories', 'Category', 'الفئات'),
        icon: 'category',
      ),
      ShortcutItem(
        type: 'booking',
        localizedTitle: _title('booking', 'Booking', 'الحجوزات'),
        icon: 'booking',
      ),
      ShortcutItem(
        type: 'explore',
        localizedTitle: _title('explore', 'Explore', 'استكشف'),
        icon: 'explore',
      ),
    ]);
  }
}
