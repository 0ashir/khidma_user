import 'package:e_demand/app/generalImports.dart';
import 'package:e_demand/utils/custom_timeago.dart';

abstract class LanguageDataState {}

class LanguageDataInitial extends LanguageDataState {}

class GetLanguageDataInProgress extends LanguageDataState {}

class GetLanguageDataSuccess extends LanguageDataState {
  final dynamic jsonData;
  final AppLanguage currentLanguage;

  GetLanguageDataSuccess({
    required this.jsonData,
    required this.currentLanguage,
  });
}

class GetLanguageDataError extends LanguageDataState {
  final dynamic error;

  GetLanguageDataError(this.error);
}

class LanguageDataCubit extends Cubit<LanguageDataState> {
  LanguageDataCubit({SettingRepository? settingRepository})
    : _settingRepository = settingRepository ?? SettingRepository(),
      super(LanguageDataInitial());

  final SettingRepository _settingRepository;

  /// Load English language data from local assets as fallback
  Future<Map<String, dynamic>> _loadFallbackEnglishData() async {
    try {
      final String jsonString = await rootBundle.loadString(
        'assets/languages/en.json',
      );
      return json.decode(jsonString) as Map<String, dynamic>;
    } catch (e) {
      // Return empty map if even local file fails to load
      return {};
    }
  }

  Future<Map<String, dynamic>> _loadFallbackLanguageData(
    String languageCode,
  ) async {
    final fallbackData = await _loadFallbackEnglishData();
    if (!AppLocalization.isArabicLanguageCode(languageCode)) {
      return fallbackData;
    }

    final arabicData =
        json.decode(await rootBundle.loadString('assets/languages/ar.json'))
            as Map<String, dynamic>;
    fallbackData.addAll(arabicData);
    return fallbackData;
  }

  /// Creates fallback English language object
  AppLanguage _createFallbackEnglishLanguage() {
    return const AppLanguage(
      id: 'en_fallback',
      languageCode: 'en',
      languageName: 'English',
      imageURL: 'assets/images/flags/aus.png',
      isRtl: '0',
      isDefault: true,
    );
  }

  Future<void> getLanguageData({required AppLanguage languageData}) async {
    try {
      emit(GetLanguageDataInProgress());

      // Quick check: Get stored data once
      final storedLanguage = HiveRepository.getCurrentLanguage();
      final storedJsonData = HiveRepository.getLanguageJsonData();

      // Single condition check: Use cached data if language matches and updated_at is same
      final canUseCachedData =
          storedLanguage != null &&
          storedJsonData != null &&
          storedLanguage.languageCode == languageData.languageCode &&
          (languageData.updatedAt == null && storedLanguage.updatedAt == null ||
              (languageData.updatedAt != null &&
                  storedLanguage.updatedAt != null &&
                  languageData.updatedAt == storedLanguage.updatedAt));

      if (canUseCachedData) {
        // Use stored data - no API call needed
        _setTimeagoLocale(
          storedLanguage.languageCode,
          Map<String, dynamic>.from(storedJsonData),
        );
        ClarityService.logAction(ClarityActions.languageChanged, {
          'language_code': languageData.languageCode,
          'fallback': false,
          'source': 'cached',
        });
        ClarityService.setTag('language', languageData.languageCode);
        emit(
          GetLanguageDataSuccess(
            jsonData: storedJsonData,
            currentLanguage: storedLanguage,
          ),
        );
        return;
      }

      // Fetch from API only when needed
      final jsonData = await _settingRepository.getLanguageJsonData(
        languageData.languageCode,
      );

      // Check if data is empty
      if (jsonData.isEmpty) {
        final fallbackData = await _loadFallbackLanguageData(
          languageData.languageCode,
        );
        final fallbackLanguage =
            AppLocalization.isArabicLanguageCode(languageData.languageCode)
            ? languageData
            : _createFallbackEnglishLanguage();
        _setTimeagoLocale(fallbackLanguage.languageCode, fallbackData);
        ClarityService.logAction(ClarityActions.languageChanged, {
          'language_code': fallbackLanguage.languageCode,
          'fallback': true,
        });
        ClarityService.setTag('language', fallbackLanguage.languageCode);
        emit(
          GetLanguageDataSuccess(
            jsonData: fallbackData,
            currentLanguage: fallbackLanguage,
          ),
        );
      } else {
        // Store the fetched data in Hive
        await HiveRepository.storeLanguage(data: jsonData, lang: languageData);

        _setTimeagoLocale(
          languageData.languageCode,
          Map<String, dynamic>.from(jsonData),
        );
        ClarityService.logAction(ClarityActions.languageChanged, {
          'language_code': languageData.languageCode,
          'fallback': false,
          'source': 'api',
        });
        ClarityService.setTag('language', languageData.languageCode);
        emit(
          GetLanguageDataSuccess(
            jsonData: jsonData,
            currentLanguage: languageData,
          ),
        );
      }
    } catch (e) {
      // On error, try to use stored data if available and language matches
      final storedLanguage = HiveRepository.getCurrentLanguage();
      final storedJsonData = HiveRepository.getLanguageJsonData();

      if (storedLanguage != null &&
          storedJsonData != null &&
          storedLanguage.languageCode == languageData.languageCode) {
        _setTimeagoLocale(
          storedLanguage.languageCode,
          Map<String, dynamic>.from(storedJsonData),
        );
        ClarityService.logAction(ClarityActions.languageChanged, {
          'language_code': storedLanguage.languageCode,
          'fallback': false,
          'source': 'cached_on_error',
          'error': e.toString(),
        });
        ClarityService.setTag('language', storedLanguage.languageCode);
        emit(
          GetLanguageDataSuccess(
            jsonData: storedJsonData,
            currentLanguage: storedLanguage,
          ),
        );
        return;
      }

      final fallbackData = await _loadFallbackLanguageData(
        languageData.languageCode,
      );
      final fallbackLanguage =
          AppLocalization.isArabicLanguageCode(languageData.languageCode)
          ? languageData
          : _createFallbackEnglishLanguage();
      _setTimeagoLocale(fallbackLanguage.languageCode, fallbackData);
      ClarityService.logAction(ClarityActions.languageChanged, {
        'language_code': fallbackLanguage.languageCode,
        'fallback': true,
        'error': e.toString(),
      });
      ClarityService.setTag('language', fallbackLanguage.languageCode);
      emit(
        GetLanguageDataSuccess(
          jsonData: fallbackData,
          currentLanguage: fallbackLanguage,
        ),
      );
    }
  }

  Future<void> setLanguageData({
    required AppLanguage languageData,
    required dynamic jsonData,
  }) async {
    _setTimeagoLocale(
      languageData.languageCode,
      Map<String, dynamic>.from(jsonData),
    );
    emit(
      GetLanguageDataSuccess(jsonData: jsonData, currentLanguage: languageData),
    );
  }

  void _setTimeagoLocale(String languageCode, Map<String, dynamic> jsonData) {
    try {
      CustomTimeago.setLocaleMessages(
        languageCode,
        JsonTimeagoMessages(jsonData),
      );
      CustomTimeago.setDefaultLocale(languageCode);
    } catch (e) {
      CustomTimeago.setDefaultLocale('en');
    }
  }
}
