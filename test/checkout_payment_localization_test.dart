import 'dart:io';

import 'package:e_demand/app/appLocalization.dart';
import 'package:e_demand/cubits/language/languageDataCubit.dart';
import 'package:e_demand/data/model/appLanguageModel.dart';
import 'package:e_demand/data/repository/hiveRepository.dart';
import 'package:e_demand/data/repository/settingRepository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

void main() {
  late Directory storage;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    storage = await Directory.systemTemp.createTemp('checkout-locale-test');
    Hive.init(storage.path);
    await Hive.openBox(HiveRepository.languageBoxKey);
    await AppLocalization.preloadBundled();
  });

  tearDownAll(() async {
    await Hive.close();
    await storage.delete(recursive: true);
  });

  test('Arabic checkout labels override cached language data', () async {
    await Hive.box(HiveRepository.languageBoxKey).put(
      HiveRepository.languageJsonDataKey,
      {'choosePaymentMethod': 'Choose Payment Method'},
    );

    for (final locale in [
      const Locale('ar'),
      const Locale('ar-AE'),
      const Locale('ara'),
      const Locale('arb'),
    ]) {
      final localization = AppLocalization(locale);
      expect(localization.loadSync(), isTrue);
      expect(
        localization.getTranslatedValues('choosePaymentMethod'),
        'اختر طريقة الدفع',
      );
      expect(
        localization.getTranslatedValues('creditDebitCard'),
        'بطاقة ائتمان / خصم',
      );
      expect(
        localization.getTranslatedValues('acceptedCards'),
        'فيزا، ماستركارد، أمريكان إكسبريس',
      );
      expect(localization.getTranslatedValues('applePay'), 'آبل باي');
      expect(
        localization.getTranslatedValues('payAtService'),
        'الدفع عند الخدمة',
      );
      expect(
        localization.getTranslatedValues('payAtServiceDescription'),
        'ادفع نقداً بعد إتمام الخدمة',
      );
      expect(localization.getTranslatedValues('confirmBooking'), 'تأكيد الحجز');
      expect(
        localization.getTranslatedValues('billingSameAsServiceAddress'),
        'عنوان الفوترة هو نفسه عنوان الخدمة',
      );
      expect(
        localization.getTranslatedValues('writeInstruction'),
        'اكتب تعليمات',
      );
    }
  });

  test(
    'Arabic selection uses bundled translations when the API fails',
    () async {
      for (final repository in [
        _LanguageRepositoryStub(),
        _LanguageRepositoryStub(fail: true),
      ]) {
        final cubit = LanguageDataCubit(settingRepository: repository);
        await cubit.getLanguageData(
          languageData: const AppLanguage(
            languageCode: 'ar',
            languageName: 'Arabic',
            isRtl: '1',
          ),
        );

        final state = cubit.state as GetLanguageDataSuccess;
        expect(state.currentLanguage.languageCode, 'ar');
        expect(state.jsonData['choosePaymentMethod'], 'اختر طريقة الدفع');
        expect(state.jsonData['confirmBooking'], 'تأكيد الحجز');
        await cubit.close();
      }
    },
  );
}

class _LanguageRepositoryStub extends SettingRepository {
  _LanguageRepositoryStub({this.fail = false});

  final bool fail;

  @override
  Future<Map<String, dynamic>> getLanguageJsonData(String languageCode) async {
    if (fail) throw Exception('offline');
    return {};
  }
}
