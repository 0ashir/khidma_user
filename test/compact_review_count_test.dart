import 'package:e_demand/ui/screens/category/widgets/categoryProviderCard.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('review counts are shortened and never rounded up', () {
    expect(compactReviewCount(0), '0');
    expect(compactReviewCount(987), '987');
    expect(compactReviewCount(1000), '1K');
    expect(compactReviewCount(1200), '1.2K');
    expect(compactReviewCount(1999), '1.9K');
    expect(compactReviewCount(15400), '15K');
  });
}
