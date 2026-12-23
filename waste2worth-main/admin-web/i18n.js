// Tiny i18n for the static site: English text is the key; translateDom() swaps text nodes.
const AR = {
  // landing
  'Turn food waste into': 'حوّل الأكل اللي بيترمي لـ', 'worth': 'قيمة', '.': '.',
  'Waste2Worth helps restaurants, hotels, supermarkets and homes track stock and waste, forecast demand with AI, discount food before it expires, and deliver surplus meals to the charities that need them.':
    'Waste2Worth بيساعد المطاعم والفنادق والسوبر ماركت والبيوت يتابعوا المخزن والهدر، ويعرفوا الطلب هيبقى قد إيه بالذكاء الاصطناعي، ويعملوا خصم قبل ما الصلاحية تخلص، ويوصّلوا الأكل الزيادة للجمعيات اللي محتاجاه.',
  'See Waste2Worth in 5 minutes': 'شوف Waste2Worth في 5 دقايق',
  'From the problem of wasted food to how each user works in the app. Jump to any part, or speed the video up.': 'من مشكلة الأكل اللي بيترمي لحد إزاي كل مستخدم بيشتغل على الأبلكيشن. اختار الجزء اللي يهمك، أو سرّع الفيديو.',
  'Speed': 'السرعة', 'Voice-over in Egyptian Arabic.': 'التعليق الصوتي بالعربي المصري.',
  'The problem': 'المشكلة', 'The solution': 'الحل', 'Who uses it': 'مين بيستخدمه', 'Food providers': 'مقدّم الأكل', 'Discounts & donations': 'الخصم والتبرع',
  'Ask the Chef': 'اسأل الشيف', 'Charities': 'الجمعيات الخيرية', 'Drivers': 'السواقين', 'Admin': 'الأدمن', 'The results': 'النتيجة',
  'Open the app': 'افتح الأبلكيشن', 'Admin dashboard': 'لوحة الأدمن', 'Download Android APK': 'نزّل أبلكيشن الأندرويد',
  'Inventory & expiry': 'المخزن والصلاحية', 'Every batch tracked with expiry alerts, so nothing is forgotten in the fridge.': 'كل دفعة متابعة وليها تنبيه صلاحية، فمفيش حاجة هتتنسي في التلاجة.',
  'AI forecasting': 'توقعات بالذكاء الاصطناعي',
  'Waste-risk classifier (89.4% accuracy) and demand forecaster validated on 456k real orders: 32.6% less over-preparation.': 'موديل توقع الهدر (دقته 89.4%) وموديل توقع الطلب اتجرّب على 456 ألف أوردر حقيقي: تحضير زيادة أقل بـ 32.6%.',
  'Charity matching': 'ترشيح الجمعيات', 'Surplus is matched to verified charities by need, distance and capacity.': 'الأكل الزيادة بيروح لأنسب جمعية موثّقة حسب احتياجها وبُعدها وسعتها.',
  'Safe delivery': 'توصيل آمن', 'Drivers record food-safety checks and track each delivery to the door.': 'السواقين بيسجلوا فحص سلامة الأكل وبيتابعوا كل توصيلة لحد الباب.',
  'Impact reports': 'تقارير الأثر', 'Food rescued, waste per branch and CO₂ avoided – updated live.': 'الأكل اللي اتنقذ، والهدر في كل فرع، والـ CO₂ اللي اتوفّر – بيتحدّث لحظة بلحظة.',
  'Software Engineering project · Arab Academy for Science, Technology & Maritime Transport · College of Computing & Information Technology':
    'مشروع هندسة برمجيات · الأكاديمية العربية للعلوم والتكنولوجيا والنقل البحري · كلية الحاسبات وتكنولوجيا المعلومات',
  // admin
  'Sign in with an administrator account': 'ادخل بحساب أدمن', 'Email': 'الإيميل', 'Password': 'الباسورد',
  'Sign in': 'دخول', 'Sign out': 'خروج', 'This account is not an administrator.': 'الحساب ده مش أدمن.',
  '📊 Overview': '📊 نظرة عامة', '🏪 Organizations': '🏪 الأماكن', '🤝 Charities': '🤝 الجمعيات', '👤 Users': '👤 اليوزرز',
  '🚚 Donations & delivery': '🚚 التبرعات والتوصيل', '🤖 AI models': '🤖 الذكاء الاصطناعي',
  'Overview': 'نظرة عامة', 'Live data from all organizations in the pilot': 'أرقام لايف من كل الأماكن المشتركة', '↻ Refresh': '↻ تحديث',
  'Waste trend (kg per month)': 'الهدر ماشي إزاي (كيلو في الشهر)', 'Food rescued vs CO₂ avoided': 'الأكل اللي اتنقذ والـ CO₂ اللي اتوفّر',
  'Waste by branch (kg)': 'الهدر في كل فرع (كيلو)', 'Waste by food category': 'الهدر حسب نوع الأكل', 'Root causes of waste': 'أسباب الهدر',
  'Top environmental impact (kg CO₂e)': 'الأكتر تأثير على البيئة (كيلو CO₂e)',
  'Total food wasted': 'إجمالي الأكل اللي اترمى', 'Food rescued & donated': 'أكل اتنقذ واتبرع بيه', 'CO₂e avoided': 'CO₂e اتوفّر',
  'Batches expiring in 3 days': 'دفعات صلاحيتها هتخلص خلال 3 أيام', 'Open donations': 'تبرعات مستنية', 'Verified charities': 'جمعيات موثّقة', 'Organizations': 'الأماكن',
  '⚠️ Waste spikes detected (FR 3)': '⚠️ الهدر زاد فجأة (FR 3)', '✅ No unusual waste spikes in the last day': '✅ مفيش زيادة غريبة في الهدر آخر يوم',
  'Branch': 'الفرع', 'Date': 'التاريخ', 'Wasted': 'اترمى', 'Normal limit': 'الحد العادي',
  'Waste (kg)': 'الهدر (كيلو)', 'Rescued (kg)': 'اتنقذ (كيلو)', 'CO₂ avoided (kg)': 'CO₂ اتوفّر (كيلو)',
  'Organizations & branches': 'الأماكن والفروع', 'Food providers using the system': 'الأماكن اللي بتستخدم السيستم',
  'Organization': 'المكان', 'Type': 'النوع', 'Registration': 'رقم التسجيل', 'City': 'المدينة', 'Branches': 'الفروع',
  'Charities': 'الجمعيات', 'Verify charities before they can receive donations': 'وثّق الجمعيات الأول عشان يقدروا يستلموا تبرعات',
  'Charity': 'الجمعية', 'Capacity': 'السعة', 'Needs': 'محتاجة', 'Verification': 'التوثيق',
  'Users': 'اليوزرز', 'Manage roles and account status': 'تحكّم في صلاحيات وحالة الحسابات', 'Name': 'الاسم', 'Joined': 'اشترك يوم',
  'Role': 'الصلاحية', 'Status': 'الحالة', 'No users yet': 'لسه مفيش يوزرز',
  'Donations & delivery': 'التبرعات والتوصيل', 'Every donation from branch to charity': 'كل تبرع من الفرع لحد الجمعية',
  'Qty': 'الكمية', 'Match': 'المناسبة', 'Delivery': 'التوصيل',
  'AI models': 'الذكاء الاصطناعي', 'Evaluated on a separate 20% test set (NFR 5)': 'اتقيّم على 20% من الداتا منفصلين للاختبار (NFR 5)',
  'Waste-level classifier accuracy (XGBoost) · target ≥ 80%': 'دقة توقع مستوى الهدر (XGBoost) · الهدف ≥ 80%',
  'Demand forecast error (MAPE, XGBoost) · target ≤ 20%': 'خطأ توقع الطلب (MAPE, XGBoost) · الهدف ≤ 20%',
  'Training records (Kaggle food-waste dataset)': 'تسجيلات التدريب (داتا Kaggle)', 'Classifier comparison (accuracy)': 'مقارنة الموديلات (الدقة)',
  'Live forecast accuracy (stored forecasts)': 'دقة التوقعات المتسجلة', 'Model version': 'نسخة الموديل', 'Forecasts': 'عدد التوقعات', 'Error (MAPE)': 'الخطأ (MAPE)',
  'Most important factors – waste level: remaining stock, shelf life, units sold · demand: business type, weather, promotion.':
    'أهم العوامل – الهدر: الكمية الباقية ومدة الصلاحية واللي اتباع · الطلب: نوع المكان والجو والعروض.',
  'Validated on real data – Genpact meal-delivery dataset (456,548 weekly records)': 'اتجرّب على داتا حقيقية – شركة توصيل وجبات Genpact (456,548 تسجيل أسبوعي)',
  'Less over-preparation (potential waste) than "same as last week"': 'تحضير زيادة (هدر محتمل) أقل من "زي الأسبوع اللي فات"',
  'Forecast error at planning level (centre × category × week)': 'خطأ التوقع على مستوى التخطيط (مركز × نوع × أسبوع)',
  'R² on the last 10 weeks (time-based test)': 'R² على آخر 10 أسابيع (اختبار بالزمن)',
  'Charity updated': 'الجمعية اتعدّلت', 'User updated': 'اليوزر اتعدّل',
  // codes
  'Bakery': 'عيش ومخبوزات', 'Dairy': 'ألبان', 'Fruits': 'فاكهة', 'Meat': 'لحوم', 'Vegetables': 'خضار', 'Prepared Food': 'أكل جاهز',
  'Expired': 'خلصت صلاحيته', 'Overproduction': 'اتعمل زيادة', 'Low demand': 'محدش طلبه', 'Storage issue': 'مشكلة في التخزين', 'Spoiled': 'باظ', 'Damaged': 'بايظ', 'Other': 'حاجة تانية',
  'Available': 'متاح', 'Matched': 'اتوصّل لجمعية', 'Picked up': 'اتاستلم', 'Delivered': 'وصل', 'Cancelled': 'اتلغى', 'Proposed': 'مستني الرد',
  'Accepted': 'اتقبل', 'Rejected': 'اترفض', 'Completed': 'خلص', 'Scheduled': 'متجدول', 'In transit': 'في السكة', 'Failed': 'فشل',
  'Pending': 'تحت المراجعة', 'Verified': 'موثّقة', 'Active': 'شغّال', 'Suspended': 'موقوف', 'Open': 'فاتح', 'Closed': 'قافل',
  'Restaurant': 'مطعم', 'Hotel': 'فندق', 'Supermarket': 'سوبر ماركت', 'Cafeteria': 'كافيتريا', 'Cloud kitchen': 'مطبخ أونلاين', 'Household': 'بيت',
  'Decision Tree': 'شجرة القرار', 'Logistic Reg.': 'الانحدار اللوجستي', 'Random Forest': 'الغابة العشوائية', 'XGBoost': 'XGBoost', 'accuracy %': 'الدقة %',
};
let lang = (() => { try { return localStorage.getItem('lang') || 'en'; } catch { return 'en'; } })();
const T = (s) => (lang === 'ar' ? AR[s] ?? s : s);

function translateDom(root = document.body) {
  document.documentElement.lang = lang;
  document.documentElement.dir = lang === 'ar' ? 'rtl' : 'ltr';
  const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT);
  let node;
  while ((node = walker.nextNode())) {
    if (node.parentElement && ['SCRIPT', 'STYLE'].includes(node.parentElement.tagName)) continue;
    if (node.__en === undefined) node.__en = node.nodeValue;
    const key = node.__en.trim();
    node.nodeValue = lang === 'ar' && AR[key] !== undefined ? node.__en.replace(key, AR[key]) : node.__en;
  }
  document.querySelectorAll('[data-lang-btn]').forEach((b) => (b.textContent = lang === 'ar' ? 'English' : 'العربية'));
}

function toggleLang() {
  lang = lang === 'ar' ? 'en' : 'ar';
  try { localStorage.setItem('lang', lang); } catch {}
  translateDom();
  if (typeof onLangChange === 'function') onLangChange();
}
