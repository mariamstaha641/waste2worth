/**
 * Waste2Worth – Phase 3 Feedback Questionnaire
 * Google Apps Script that creates the Google Form + a linked response sheet.
 * Run createWaste2WorthSurvey() once from script.google.com.
 */
function createWaste2WorthSurvey() {
  var form = FormApp.create('Waste2Worth – Food Waste Survey | استبيان الهدر في الأكل');
  form.setDescription(
    'We are a Software Engineering team at the Arab Academy (AASTMT) building "Waste2Worth", ' +
    'an app that helps restaurants, supermarkets and homes reduce food waste and donate surplus food to charities.\n' +
    'احنا فريق هندسة برمجيات في الأكاديمية العربية، بنعمل تطبيق Waste2Worth لتقليل هدر الأكل والتبرع بالفائض للجمعيات.\n\n' +
    'The survey takes about 2 minutes. Answers are anonymous and used only for our university project.\n' +
    'الاستبيان بياخد حوالي دقيقتين، والإجابات بدون أسماء وهتستخدم للمشروع بس.');
  form.setCollectEmail(false);
  form.setProgressBar(true);
  form.setConfirmationMessage('Thank you! شكرًا لمشاركتك 🌱');

  // ---------- Section 1: About you ----------
  form.addMultipleChoiceItem().setTitle('1. Which group describes you best? | أنت من أي فئة؟').setRequired(true)
    .setChoiceValues([
      'Student | طالب',
      'Food business (restaurant, hotel, supermarket, cafeteria) | شغال في مجال الأكل',
      'Doctor / healthcare | دكتور / مجال صحي',
      'Software engineer / IT | مهندس برمجيات',
      'Charity / volunteer | جمعية خيرية / متطوع',
      'Other user | مستخدم عادي'
    ]);
  form.addMultipleChoiceItem().setTitle('2. Age | السن').setRequired(true)
    .setChoiceValues(['Under 18', '18–24', '25–34', '35–44', '45+']);

  // ---------- Section 2: Food waste today ----------
  form.addPageBreakItem().setTitle('Food waste today | الهدر حاليًا');
  form.addMultipleChoiceItem().setTitle('3. How often is food thrown away at your home or workplace? | قد إيه بيترمي أكل في البيت أو الشغل؟').setRequired(true)
    .setChoiceValues(['Daily | يوميًا', 'A few times a week | كذا مرة في الأسبوع', 'Weekly | مرة في الأسبوع', 'Rarely | نادرًا', 'Never | أبدًا']);
  form.addCheckboxItem().setTitle('4. What are the main reasons? (choose all that apply) | إيه الأسباب الأساسية؟').setRequired(true)
    .setChoiceValues([
      'Food expired before use | الصلاحية خلصت',
      'Cooked / bought too much | طبخنا أو اشترينا زيادة',
      'Low demand, nobody ate it | محدش أكله',
      'Bad storage (fridge, heat) | تخزين غلط',
      'Forgot it was there | نسيناه'
    ]).showOtherOption(true);
  form.addMultipleChoiceItem().setTitle('5. Do you track expiry dates of the food you have? | بتتابع تواريخ الصلاحية؟').setRequired(true)
    .setChoiceValues(['Always | دايمًا', 'Sometimes | أحيانًا', 'Never | لأ']);
  form.addMultipleChoiceItem().setTitle('6. What usually happens to extra edible food? | الأكل الزيادة الصالح بيروح فين؟').setRequired(true)
    .setChoiceValues(['Thrown away | بيترمي', 'Given to people / charity | بيتدى لناس أو جمعية', 'Eaten later | بيتاكل بعدين', 'Sold at a discount | بيتباع بخصم'])
    .showOtherOption(true);

  // ---------- Section 3: The Waste2Worth idea ----------
  form.addPageBreakItem().setTitle('The Waste2Worth app | فكرة التطبيق');
  form.addScaleItem().setTitle('7. How useful would an app be that alerts you before food expires and suggests a discount or donation? | قد إيه التطبيق ده هيفيدك؟')
    .setBounds(1, 5).setLabels('Not useful | مش مفيد', 'Very useful | مفيد جدًا').setRequired(true);
  form.addCheckboxItem().setTitle('8. Which features would you use? (choose all that apply) | أنهي مميزات هتستخدمها؟').setRequired(true)
    .setChoiceValues([
      'Expiry alerts | تنبيه قبل انتهاء الصلاحية',
      'Demand forecasting (how much to prepare) | توقع الكمية المطلوبة',
      'Discount suggestions for near-expiry food | اقتراح خصومات',
      'Matching surplus food with nearby charities | ربط الفائض بأقرب جمعية',
      'Delivery tracking for donations | تتبع توصيل التبرعات',
      'Waste & CO₂ reports | تقارير الهدر والأثر البيئي',
      'Insights dashboard | داشبورد بالإحصائيات'
    ]);
  form.addMultipleChoiceItem().setTitle('9. Would you donate surplus food if pickup and delivery were organized for you? | هتتبرع بالأكل الزيادة لو التوصيل متنظم؟').setRequired(true)
    .setChoiceValues(['Yes | أيوه', 'Maybe | ممكن', 'No | لأ']);
  form.addScaleItem().setTitle('10. How much would you trust AI recommendations (forecasts, discounts, charity matching)? | قد إيه هتثق في اقتراحات الذكاء الاصطناعي؟')
    .setBounds(1, 5).setLabels('No trust | مش هثق', 'Full trust | هثق جدًا').setRequired(true);
  form.addCheckboxItem().setTitle('11. What would worry you about using the app? | إيه اللي ممكن يقلقك؟').setRequired(true)
    .setChoiceValues(['Food safety of donated food | سلامة الأكل المتبرع بيه', 'Privacy of my data | خصوصية البيانات',
                      'Cost | التكلفة', 'Takes too much time to use | بياخد وقت', 'Nothing | ولا حاجة']);
  form.addScaleItem().setTitle('12. How important is it for you to see the environmental impact (CO₂ saved) of reducing waste? | قد إيه مهم تشوف الأثر البيئي؟')
    .setBounds(1, 5).setLabels('Not important | مش مهم', 'Very important | مهم جدًا').setRequired(true);

  // ---------- Section 4: Food businesses (optional) ----------
  form.addPageBreakItem().setTitle('Only if you work in a food business | لو شغال في مجال الأكل بس')
    .setHelpText('Others can skip to the last question. | الباقي يتخطى للسؤال الأخير.');
  form.addMultipleChoiceItem().setTitle('13. Approximately how much surplus food does your place have per day? | تقريبًا قد إيه الفائض في اليوم؟')
    .setChoiceValues(['Less than 2 kg', '2–10 kg', '10–30 kg', 'More than 30 kg', "I don't know | مش عارف"]);
  form.addMultipleChoiceItem().setTitle('14. How do you currently decide how much food to prepare or order? | بتقرروا الكمية إزاي حاليًا؟')
    .setChoiceValues(['Experience / guessing | بالخبرة والتقدير', 'Past sales records | من مبيعات قبل كده', 'Software / system | سيستم'])
    .showOtherOption(true);

  form.addParagraphTextItem().setTitle('15. Any suggestions for the app? | أي اقتراحات للتطبيق؟');

  // Link a response spreadsheet for analysis
  var ss = SpreadsheetApp.create('Waste2Worth Survey Responses');
  form.setDestination(FormApp.DestinationType.SPREADSHEET, ss.getId());

  Logger.log('Share link: ' + form.getPublishedUrl());
  Logger.log('Edit link:  ' + form.getEditUrl());
  Logger.log('Sheet:      ' + ss.getUrl());
}
