# Waste2Worth – Mobile App (Flutter)

Flutter app for Android (and web) connected to the Supabase database in `../database`.

## Roles & screens
| Role | Screens |
|---|---|
| All | Splash, Login, Register (choose account type → details), Forgot password, Profile, Notifications |
| Food provider / staff / admin | **Home dashboard (internal insights)**: KPIs, expiry alerts, waste-spike alert, waste trend, waste by category, impact, AI model status · **Inventory**: expiry alerts with filters/search, add stock, record waste, donate · **Donations**: active/history, create donation, AI charity matching & allocation · **Reports**: waste analysis (root causes), demand forecast, smart discount suggestions (approve/reject) · Organizations & branches, staff management, charity directory |
| Ask the Chef (providers & charities) | Chatbot: type the food you have in Egyptian Arabic or English → recipes ranked by how much of your food they use, missing ingredients, quick filter (≤ 30 min), "use what is expiring" from inventory, full recipe with steps |
| Charity | Food offers (accept/decline), received history, charity profile (needed food types, capacity) |
| Driver | Available jobs, my deliveries, delivery details with status steps, food safety check (temperature, packaging, condition) |

Requirement coverage: FR 1 inventory & expiry · FR 2 forecast & waste patterns · FR 3 waste-spike alerts · FR 4 discounts · FR 5 charity matching · FR 6 delivery & safety · FR 7 impact reports.

## Run
```bash
cd mobile
flutter pub get
flutter run            # Android device / emulator
flutter run -d chrome  # web
```
Android APK: built automatically by GitHub Actions on every push → **Releases → apk-latest → app-release.apk**.

## Structure
- `lib/config.dart` Supabase URL + publishable key
- `lib/data/repo.dart` every database query
- `lib/theme.dart` design system from Stitch (Verdant Harvest)
- `lib/screens/{auth,provider,charity,driver,common}` screens
- `test/` unit tests
