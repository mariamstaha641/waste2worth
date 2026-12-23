import 'package:flutter_test/flutter_test.dart';
import 'package:waste2worth/data/ingredients.dart';

void main() {
  group('Chef chatbot – ingredient parser', () {
    test('Egyptian Arabic sentence with "و" prefixes', () {
      final r = parseIngredients('عندي بيض وطماطم وشوية جبنة');
      expect(r, containsAll(['egg', 'tomato', 'cheese']));
    });

    test('Longest Arabic phrase wins (جبنة رومي -> parmesan, not plain cheese)', () {
      final r = parseIngredients('جبنة رومي ومكرونة');
      expect(r, containsAll(['parmesan cheese', 'pasta']));
      expect(r, isNot(contains('cheese')));
    });

    test('Different Arabic spellings map to the same ingredient', () {
      expect(parseIngredients('ثوم'), ['garlic']);
      expect(parseIngredients('توم'), ['garlic']);
      expect(parseIngredients('أرز'), ['rice']);
    });

    test('English input separated by commas and "and"', () {
      final r = parseIngredients('I have eggs, tomatoes and cheese');
      expect(r, containsAll(['eggs', 'tomatoes', 'cheese']));
    });

    test('Nothing recognisable returns an empty list', () {
      expect(parseIngredients('مرحبا'), isEmpty);
    });

    test('Molokhia is not translated to spinach – it is reported as unsupported', () {
      expect(parseIngredients('عندي ملوخية وفراخ'), ['chicken']);
      expect(unsupportedIn('عندي ملوخية وفراخ'), ['ملوخية']);
      expect(unsupportedIn('مش عارف أعمل إيه بالبيض'), isEmpty);
    });

    test('Ghee (سمنة) is ghee, not butter', () {
      expect(parseIngredients('سمنة'), ['ghee']);
    });

    test('Inventory items map to recipe keywords', () {
      expect(keywordForFoodItem('Chicken breast'), 'chicken');
      expect(keywordForFoodItem('Fresh milk'), 'milk');
      expect(keywordForFoodItem('Sandwich box'), isNull);
    });
  });
}
