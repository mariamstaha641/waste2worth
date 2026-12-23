import 'package:flutter_test/flutter_test.dart';
import 'package:waste2worth/data/repo.dart';
import 'package:waste2worth/widgets/common.dart';

void main() {
  group('formatting helpers', () {
    test('fmt formats numbers with thousands separator and one decimal', () {
      expect(fmt(1234.56), '1,234.6');
      expect(fmt(0), '0');
      expect(fmt(null), '0');
    });

    test('pretty turns database codes into labels', () {
      expect(pretty('low_demand'), 'Low demand');
      expect(pretty('storage_issue'), 'Storage issue');
      expect(pretty(null), '-');
    });

    test('n parses numbers coming from the API', () {
      expect(n(5), 5);
      expect(n('12.5'), 12.5);
      expect(n(null), 0);
      expect(n('abc'), 0);
    });

    test('roleOf reads the role name from the profile row', () {
      expect(Repo.roleOf({'role': {'name': 'charity'}}), 'charity');
      expect(Repo.roleOf(null), 'food_provider');
    });
  });
}
