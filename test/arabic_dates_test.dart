import 'package:e_demand/app/generalImports.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'short weekdays are all different in Arabic and unchanged in English',
    () {
      const ar = [
        'الأحد', 'الاثنين', 'الثلاثاء', 'الأربعاء', //
        'الخميس', 'الجمعة', 'السبت',
      ];
      expect(ar.map((d) => d.shortWeekday).toSet().length, 7);
      expect('الأحد'.shortWeekday, 'أحد');
      expect('Monday'.shortWeekday, 'Mon');
    },
  );
}
