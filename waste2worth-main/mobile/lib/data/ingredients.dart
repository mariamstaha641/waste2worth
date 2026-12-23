/// Turns what the user types (Egyptian Arabic or English) into English ingredient keywords
/// that match the recipe dataset, e.g. "عندي بيض وطماطم وشوية جبنة" -> [egg, tomato, cheese].

/// Arabic (normalized) -> English keyword. Several spellings map to the same keyword.
const Map<String, String> arabicIngredients = {
  'بيض': 'egg', 'بيضه': 'egg', 'بيضتين': 'egg',
  'طماطم': 'tomato', 'قوطه': 'tomato', 'صلصه': 'tomato sauce', 'معجون طماطم': 'tomato paste',
  'بطاطس': 'potato', 'بطاطا': 'sweet potato', 'بصل': 'onion', 'بصل اخضر': 'green onion', 'توم': 'garlic', 'ثوم': 'garlic',
  'فراخ': 'chicken', 'فرخه': 'chicken', 'دجاج': 'chicken', 'صدور فراخ': 'chicken breast', 'وراك': 'chicken thigh',
  'لحمه مفرومه': 'ground beef', 'لحمه': 'beef', 'لحم': 'beef', 'كفته': 'ground beef', 'سجق': 'sausage', 'بسطرمه': 'pastrami',
  'سمك': 'fish', 'فيليه': 'fish fillet', 'تونه': 'tuna', 'جمبري': 'shrimp', 'سلمون': 'salmon', 'سردين': 'sardine',
  'رز': 'rice', 'ارز': 'rice', 'مكرونه': 'pasta', 'اسباجتي': 'spaghetti', 'شعريه': 'noodles',
  'عيش': 'bread', 'خبز': 'bread', 'توست': 'bread', 'كرواسون': 'croissant',
  'جبنه رومي': 'parmesan cheese', 'جبنه موتزاريلا': 'mozzarella cheese', 'موتزاريلا': 'mozzarella cheese', 'شيدر': 'cheddar cheese',
  'جبنه قريش': 'cottage cheese', 'جبنه': 'cheese', 'لبن': 'milk', 'حليب': 'milk', 'زبادي': 'yogurt', 'قشطه': 'cream', 'كريمه': 'cream',
  'زبده': 'butter', 'سمنه': 'ghee', 'زيت زيتون': 'olive oil', 'زيت': 'oil',
  'خيار': 'cucumber', 'جزر': 'carrot', 'كوسه': 'zucchini', 'بتنجان': 'eggplant', 'باذنجان': 'eggplant',
  'فلفل الوان': 'bell pepper', 'فلفل رومي': 'bell pepper', 'فلفل حار': 'chili', 'فلفل': 'bell pepper',
  'خس': 'lettuce', 'كرنب': 'cabbage', 'قرنبيط': 'cauliflower', 'بروكلي': 'broccoli', 'سبانخ': 'spinach',
  'مشروم': 'mushroom', 'عيش غراب': 'mushroom', 'بسله': 'peas', 'فاصوليا': 'green beans', 'لوبيا': 'black-eyed peas',
  'فول': 'fava beans', 'عدس': 'lentil', 'حمص': 'chickpeas', 'ذره': 'corn', 'بقدونس': 'parsley', 'كزبره': 'cilantro',
  'شبت': 'dill', 'نعناع': 'mint', 'ريحان': 'basil', 'ليمون': 'lemon', 'برتقال': 'orange', 'موز': 'banana', 'تفاح': 'apple',
  'فراوله': 'strawberry', 'مانجا': 'mango', 'مانجو': 'mango', 'عنب': 'grape', 'بطيخ': 'watermelon', 'خوخ': 'peach',
  'كمثري': 'pear', 'اناناس': 'pineapple', 'بلح': 'dates', 'تمر': 'dates', 'زبيب': 'raisins', 'جوز الهند': 'coconut',
  'دقيق': 'flour', 'سكر': 'sugar', 'عسل': 'honey', 'شوكولاته': 'chocolate', 'كاكاو': 'cocoa', 'فانيليا': 'vanilla',
  'خميره': 'yeast', 'بيكنج بودر': 'baking powder', 'نشا': 'cornstarch', 'شوفان': 'oats', 'مكسرات': 'nuts', 'لوز': 'almond',
  'عين جمل': 'walnut', 'سوداني': 'peanut', 'زبده فول سوداني': 'peanut butter', 'طحينه': 'tahini', 'مايونيز': 'mayonnaise',
  'كاتشب': 'ketchup', 'مستردة': 'mustard', 'خل': 'vinegar', 'صويا': 'soy sauce', 'كمون': 'cumin', 'قرفه': 'cinnamon',
  'زنجبيل': 'ginger', 'بابريكا': 'paprika', 'كاري': 'curry', 'بشاميل': 'white sauce', 'كيك': 'cake', 'بسكويت': 'cookie',
};

/// Egyptian ingredients that have no real equivalent in the (food.com) recipe data.
/// The chatbot says so honestly instead of translating them wrongly (e.g. molokhia is NOT spinach).
const Map<String, String> unsupportedEgyptian = {
  'ملوخيه': 'ملوخية', 'محشي': 'محشي', 'ورق عنب': 'ورق عنب', 'فطير': 'فطير', 'كشري': 'كشري', 'رقاق': 'رقاق',
  'جبنه قديمه': 'جبنة قديمة', 'فسيخ': 'فسيخ', 'رنجه': 'رنجة', 'قلقاس': 'قلقاس', 'بامية': 'بامية', 'باميه': 'بامية',
};

/// Egyptian items in [text] that the recipe data does not cover.
List<String> unsupportedIn(String text) {
  final ar = ' ${normalizeArabic(text.toLowerCase())} ';
  return [
    for (final e in unsupportedEgyptian.entries)
      if (RegExp('(^|[\\s،,.]|و|ال|بال|وال|ب)${e.key}(?=\$|[\\s،,.])').hasMatch(ar)) e.value,
  ];
}

const Set<String> _englishStopWords = {
  'i', 'have', 'got', 'some', 'and', 'with', 'a', 'an', 'the', 'of', 'my', 'in', 'fridge', 'only', 'also', 'what', 'can',
  'make', 'cook', 'recipe', 'recipes', 'please', 'any', 'few', 'little', 'bit', 'want', 'to', 'for', 'me', 'something',
};

String normalizeArabic(String s) => s
    .replaceAll(RegExp('[أإآ]'), 'ا')
    .replaceAll('ة', 'ه')
    .replaceAll('ى', 'ي')
    .replaceAll(RegExp('[ً-ْ]'), ''); // remove diacritics

/// Returns English keywords found in [text].
List<String> parseIngredients(String text) {
  final found = <String>{};
  var ar = ' ${normalizeArabic(text.toLowerCase())} ';
  // Longest Arabic phrases first ("جبنه رومي" before "جبنه").
  final keys = arabicIngredients.keys.toList()..sort((a, b) => b.length.compareTo(a.length));
  for (final k in keys) {
    // allow the Arabic "و" (and) / "ال" (the) / "ب" (with) prefixes glued to the word
    final re = RegExp('(^|[\\s،,.]|و|ال|بال|وال|ب)$k(?=\$|[\\s،,.])');
    if (re.hasMatch(ar)) {
      found.add(arabicIngredients[k]!);
      ar = ar.replaceAll(re, ' ');
    }
  }
  // English words / phrases separated by commas or "and"
  final latin = text.toLowerCase().replaceAll(RegExp(r'[^a-z,\s-]'), ' ');
  for (final part in latin.split(RegExp(r',|\band\b|\n'))) {
    final words = part.trim().split(RegExp(r'\s+')).where((w) => w.length > 2 && !_englishStopWords.contains(w)).toList();
    if (words.isEmpty) continue;
    found.add(words.join(' '));
  }
  return found.toList();
}

/// Inventory item name (seed data) -> recipe keyword
String? keywordForFoodItem(String name) {
  final n = name.toLowerCase();
  const map = {
    'bread': 'bread', 'croissant': 'croissant', 'cake': 'cake', 'milk': 'milk', 'cheese': 'cheese', 'yoghurt': 'yogurt',
    'yogurt': 'yogurt', 'banana': 'banana', 'orange': 'orange', 'strawberr': 'strawberry', 'chicken': 'chicken',
    'beef': 'ground beef', 'fish': 'fish', 'tomato': 'tomato', 'lettuce': 'lettuce', 'potato': 'potato', 'rice': 'rice',
    'koshari': 'lentil',
  };
  for (final e in map.entries) {
    if (n.contains(e.key)) return e.value;
  }
  return null;
}

/// English keyword -> Arabic label for showing back to the user
String arabicLabel(String en) {
  for (final e in arabicIngredients.entries) {
    if (e.value == en) return e.key;
  }
  return en;
}
