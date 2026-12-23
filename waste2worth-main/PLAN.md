# Waste2Worth – Phase 3 Plan

**Deadline:** Sunday 13 Dec 2026
**Stack:** Flutter (mobile app) · Supabase / PostgreSQL (database, auth, API) · Python / scikit-learn (AI models) · HTML + Tailwind + supabase-js (admin website)

Legend: `[x]` done · `[ ]` not done yet. Every finished item gets ticked and committed so progress is visible in the commit history.

---

## 0. Setup
- [x] Create GitHub repo and folder structure
- [x] Upload Phase 2 report → `docs/phase2/`
- [x] Upload Stitch UI designs (≈35 screens + design system) → `design/stitch/`
- [x] Upload Phase 3 whiteboard photo → `docs/phase3_whiteboard.jpg`
- [x] Write this plan

## 1. DB Implementation (`database/`)  — Fri night
- [x] Turn ERD + relational schema (16 entities) into `schema.sql` (tables, PK/FK, constraints, validation checks — NFR 3)
- [x] Roles & Row Level Security policies (admin / food provider / charity / driver — NFR 2)
- [x] Seed data (`seed.sql`) so the app and dashboard have realistic demo data
- [x] Create Supabase project and run the scripts
- [x] Views for dashboards (waste per branch, rescued kg, CO₂ avoided)

## 2. AI Models (`ml/`)  — Fri night / Sat morning
- [x] Add Kaggle `food_waste_dataset.csv` (8,000 rows)
- [x] Preprocessing notebook (same steps as Phase 2 report)
- [x] Model 1 – Waste level classification (Low/Medium/High): LR / Decision Tree / Random Forest / XGBoost → **XGBoost 89.4% accuracy**
- [x] Model 2 – Demand forecasting (regression on Daily_Demand), target error ≤ 20% (Objective 4) → **XGBoost 12.8% MAPE**
- [x] Model 3 – Expiry/discount suggestion rules + charity matching score (FR 4, FR 5) → implemented as SQL functions in `database/03_views.sql`
- [x] Feature importance / explanations (NFR 6)
- [x] Export metrics, confusion matrices and charts for the Results chapter
- [x] **Real-data validation** on Genpact Food Demand (456k records): XGBoost planning error 19.2%, **32.6% less over-preparation** than 'same as last week'
- [x] Models running live in the app: exported to SQL functions (verified 100% identical), live waste risk per batch, nightly forecasts (pg_cron), AI-aware discounts
- [x] Report notes: item vs planning error, weekly vs daily limitation (`docs/phase3/results_real_data.md`)

## 3. Mobile Development (`mobile/`)  — Sat
- [x] Flutter project, theme from `design/stitch/verdant_harvest/DESIGN.md`
- [x] Auth: splash, login, create account, choose account type, forgot password
- [x] Food provider: dashboard, branch selection, inventory overview, add inventory, waste analysis, demand forecast, smart discounts
- [x] Donations: create donation, charity discovery, donation matching/allocation, history
- [x] Delivery: overview, details, confirmation, food safety check
- [x] Profile, staff management, notifications
- [x] **Internal dashboard** – insights for the user inside the app
- [x] Connect all screens to Supabase (+ triggers in `database/05_app_support.sql`)
- [x] Unit tests + GitHub Actions workflow that builds the APK on every push
- [x] Arabic language + RTL (switch on login & profile screens)
- [x] **Ask the Chef chatbot** – user types the food they have (Egyptian Arabic or English) → recipe suggestions from 12,000 food.com recipes, "use what is expiring" from inventory, missing ingredients, full recipe steps
- [x] Food providers include homes (بيوت); Arabic switched to Egyptian dialect
- [x] Chatbot: pork/alcohol recipes hidden, filters (breakfast / main dish / desserts / vegetarian), molokhia & other Egyptian dishes reported honestly instead of wrong translation
- [x] Safety: expired food (or food expiring before pickup) blocked from donations by a database rule; chatbot never suggests expired food
- [x] Live test with real accounts for each role (provider, charity, driver)

## 4. Admin Website – External Dashboard (`admin-web/`)  — Sat night
- [x] Admin login
- [x] Visualized dashboard (waste trends, rescued food, CO₂, top wasted categories, forecasts)
- [x] Organization / branch / charity management
- [x] Connected to the same Supabase DB as the app
- [x] Arabic / English switch (landing page + admin dashboard)

## 5. Feedback – Questionnaire / Survey (`feedback/`)  — start Fri, collect until Sat night
- [x] Questionnaire (Google Form) for: students, food providers (restaurants/hotels/supermarkets), doctors, software engineers, general users → [form link](https://docs.google.com/forms/d/e/1FAIpQLSemjeU8ecFIVsPYX6Q0xWnqPmEDrqixYUcuRmDpw-0ifRfdCA/viewform)
- [x] Share link and collect responses
- [x] Analyze responses (charts + summary) → 80 responses, `feedback/survey_analysis.ipynb`, write-up in `docs/phase3/results_survey.md`

## 6. Testing (`testing/`)  — Sun morning
- [x] Test cases table (functional requirements FR 1–7) → `testing/README.md` (27/27 pass)
- [x] Non-functional checks (response time, validation, unauthorized access) + load test
- [x] Flutter unit tests for key flows (12/12)
- [x] Model evaluation on separate test set (NFR 5)
- [ ] Usability test: record waste within 2 minutes

## 7. Deployment  — Sun morning
- [x] Supabase project live
- [x] Android APK build (GitHub Actions → Release `apk-latest`)
- [x] Admin website + web app on GitHub Pages (https://2nsary.github.io/waste2worth/)
- [ ] Demo accounts for each role

## 8. Results & Phase 3 Report (`docs/phase3/`)  — Sun
- [x] Results: model metrics vs objectives, survey findings, testing results
- [x] Screenshots of the running app and dashboard
- [x] Motion graphics ad in Egyptian Arabic (9:16, 37 s) → `docs/phase3/ad/`
- [x] Phase 3 report (presentation dropped by the team)
- [ ] Final README with run instructions

---

## Needed from the team
- Who on the team owns which section (8 members)
