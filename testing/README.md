# Testing – Waste2Worth Phase 3

All results below come from runs on **12 Dec 2026** against the **live Supabase database** and the deployed app. Nothing here is simulated.

The automated suite was run a second time (**v2**) after the database was emptied for team testing and the new features were added (email sign-up, onboarding, staff linking, forecast for new branches, Arabic chef, admin dashboard). v2 creates its own test data and removes it again.

| Area | Result |
|---|---|
| Automated test cases v2 (FR 1–7, NFR 1–3, sign-up, onboarding, chef) | **41 / 41 pass** (v1: 31 / 31) |
| Live end-to-end test with real accounts (provider → charity → driver) | **pass** |
| Flutter unit tests (`mobile/test`) | **12 / 12 pass** |
| Models deployed in SQL vs. scikit-learn | **100% identical predictions** (1600/1600 and 1558/1558) |
| Load test, 100 simultaneous requests (NFR 1) | **not met** on the free tier: 68% under 3 s (target 95%) – see §4 |
| Usability test – record waste in ≤ 2 min (NFR 5) | protocol ready, to be run with users – see §6 |
| Defects found by testing and fixed | **12** – see §3 |

## 1. Automated test cases

[`run_tests.sql`](run_tests.sql) is self-contained: it creates its own test accounts **through the real sign-up trigger** (`auth.users` → `handle_new_user`), an organization and branch through `setup_organization`, a verified charity, a driver, stock and 10 days of waste history. Every case runs inside that data, and at the end the whole suite is rolled back, so nothing stays in the database and the team's real accounts are not touched (checked after the run: 0 test users, 0 test organizations left). To run it, paste the file into the Supabase SQL editor and press **Run**. Security cases act as the test charity / driver / provider (`request.jwt.claims` + `set role authenticated`) so Row Level Security is really applied. Raw output: [`results_2026-12-12_v2.json`](results_2026-12-12_v2.json) (v1 run before the reset: [`results_2026-12-12.json`](results_2026-12-12.json)). 🆕 = case added in v2.

| ID | Req. | Test case | Expected | Actual | Result |
|---|---|---|---|---|---|
| TC-AUTH-01 🆕 | FR 1 | Sign-up creates the profile, phone number and charity profile (email confirmation on) | provider + pending charity + 2 phones + charity "TC Food Bank" | 1 provider, 1 pending charity, 2 phones, charity "TC Food Bank" | ✅ PASS |
| TC-AUTH-02 🆕 | NFR 2 | Someone signs up asking for the admin role | gets food_provider, not admin | food_provider | ✅ PASS |
| TC-ONB-01 🆕 | FR 1 | A new food provider creates its organization and first branch | owner = provider, location from city, 1 phone | owner + location true, 1 phone | ✅ PASS |
| TC-ONB-02 🆕 | NFR 2 | A driver account tries to create an organization | rejected | rejected | ✅ PASS |
| TC-ONB-03 🆕 | FR 1 | Staff added by email are linked to their account (signed up before and after) | 2 linked | 2 linked | ✅ PASS |
| TC-FR1-01 | FR 1 | Stock whose expiry date is before its received date | rejected | rejected (check constraint) | ✅ PASS |
| TC-FR1-02 | FR 1 | Expiry alert for stock expiring tomorrow / expired yesterday | critical / expired | critical / expired | ✅ PASS |
| TC-FR1-03 🆕 | FR 1 | The same batch number twice in one branch | rejected | rejected (duplicate batch) | ✅ PASS |
| TC-FR2-01 | FR 2 | Waste-risk model returns a class with probabilities that sum to 1 | Low/Medium/High, sum = 1 | High, sum = 1.000000 | ✅ PASS |
| TC-FR2-02 | FR 2 | Nightly 7-day demand forecast is written by the deployed model | rows > 0, all dt-v1 | 7 rows for the test branch, 7 dt-v1 | ✅ PASS |
| TC-FR2-03 | FR 2 | Every stock batch gets an AI waste-risk level | 0 batches without a level | 0 of 1 without a level | ✅ PASS |
| TC-FR2-04 🆕 | FR 2 | A new branch with no stock gets no made-up forecast | ready = false, 0 days | ready = false, 0 days | ✅ PASS |
| TC-FR2-05 🆕 | FR 2 | After stock is added the forecast covers only the kinds of food the branch stocks | ready, 7 days, only Prepared Food | ready = true, 7 days, 0 other categories | ✅ PASS |
| TC-FR3-01 | FR 3 | A sudden 400 kg waste record (usual: 4–6 kg a day) is flagged as a spike and notified | spike detected + notification | spike rows: 1, notifications: 4 | ✅ PASS |
| TC-FR4-01 | FR 4 | Stock expiring tomorrow gets a suggested discount | 50%, suggested | 50%, suggested | ✅ PASS |
| TC-FR5-01 | FR 5 | Charity matching returns only verified charities with a 0–100 score | only verified, scores 0–100 | 1 charities, only verified = true | ✅ PASS |
| TC-FR5-02 | FR 5 | Unverified (pending) charities never appear in the matches | 0 unverified in results | 0 unverified in results (1 unverified exist) | ✅ PASS |
| TC-FR5-03 | FR 5 | Charities without an app account are not offered donations | 0 in results | 0 without an account in results | ✅ PASS |
| TC-FR6-01 | FR 6 | Donating food that has already expired | rejected by the database | rejected: Expired food cannot be donated (batch expired on 2026-12-11) | ✅ PASS |
| TC-FR6-02 | FR 6 | Charity accepts an offer → a delivery job is created automatically | delivery scheduled | delivery scheduled | ✅ PASS |
| TC-FR6-03 | FR 6 | Driver tries to pick up before a food-safety check | rejected | rejected | ✅ PASS |
| TC-FR6-04 | FR 6 | After a passed check the delivery goes picked up → in transit → delivered; donation and allocation follow | delivered / completed | delivered / completed | ✅ PASS |
| TC-FR6-05 | FR 6 | 8 kg in stock, 1 kg wasted, 7 kg donated and delivered → stock left | 0 kg | 0.00 kg | ✅ PASS |
| TC-FR6-06 | FR 6 | The same batch is promised again in a second donation | rejected | rejected | ✅ PASS |
| TC-FR7-01 | FR 7 | Admin dashboard reports waste and CO₂e for the whole platform, never negative | waste ≥ test waste (45 kg), CO₂e ≥ 0 | waste 51.00 kg, CO₂e wasted 204.0 kg | ✅ PASS |
| TC-FR7-02 | FR 7 | Admin KPI view returns the live totals | 1 row | 1 row(s) | ✅ PASS |
| TC-CHEF-01 | Chef | "I have eggs, tomatoes and cheese" (English) returns halal recipes | ≥ 1 recipe, 0 non-halal | 8 recipes, 0 non-halal | ✅ PASS |
| TC-CHEF-02 🆕 | Chef | "عندي بيض وطماطم" in Arabic returns translated recipes only | ≥ 1 recipe, all in Arabic | 8 recipes, 0 not in Arabic | ✅ PASS |
| TC-NFR1-01 | NFR 1 | Inventory screen query with both AI models | < 3000 ms | 37 ms | ✅ PASS |
| TC-NFR1-02 | NFR 1 | Restaurant dashboard (KPIs, charts, AI) | < 3000 ms | 5 ms | ✅ PASS |
| TC-NFR1-03 | NFR 1 | Ask the Chef answer (search in 12,000 recipes) | < 3000 ms | 389 ms | ✅ PASS |
| TC-NFR2-01 | NFR 2 | A charity account tries to add stock to a restaurant | blocked | blocked by RLS | ✅ PASS |
| TC-NFR2-02 | NFR 2 | A user tries to make himself admin | blocked | blocked by RLS | ✅ PASS |
| TC-NFR2-03 | NFR 2 | A driver tries to reject a charity's donation offer | blocked (0 rows) | blocked (0 rows) | ✅ PASS |
| TC-NFR2-04 | NFR 2 | A visitor who is not logged in reads the users table | 0 rows | 0 rows visible | ✅ PASS |
| TC-NFR2-05 | NFR 2 | Row Level Security is switched on for every table | 0 tables without RLS | 0 tables without RLS | ✅ PASS |
| TC-NFR2-06 | NFR 2 | A charity whose account is pending tries to accept an offer | blocked (0 rows) | blocked (0 rows) | ✅ PASS |
| TC-NFR2-07 🆕 | NFR 2 | A restaurant account opens the platform (admin) dashboard | blocked | blocked | ✅ PASS |
| TC-NFR3-01 | NFR 3 | Waste record with a negative quantity | rejected | rejected | ✅ PASS |
| TC-NFR3-02 | NFR 3 | Waste record dated in the future | rejected | rejected | ✅ PASS |
| TC-NFR3-03 | NFR 3 | Charity e-mail without a valid format | rejected | rejected | ✅ PASS |

Times measured inside the database: inventory screen with both AI models 37 ms, restaurant dashboard 5 ms, admin dashboard 243 ms, Ask the Chef 389 ms (first call, cold cache), charity matching 5 ms, 7-day forecast refresh 13 ms.

## 2. Live end-to-end test with real accounts

*Done before the data reset; the same flow is covered automatically by TC-FR5 and TC-FR6 in v2.*

Each step was done in the deployed web app (https://2nsary.github.io/waste2worth/app/) with a separate real account. Screenshots are in [`docs/phase3/explainer/shots`](../docs/phase3/explainer/shots).

| # | Role | Step | Result |
|---|---|---|---|
| 1 | Food provider (Cairo Cloud Kitchen) | Selected Koshari meal + Rice with chicken (expire tomorrow) and created donation **DON-59** (55.9 kg, pickup within 6 h) | ✅ created, matching opened (`05_donate`, `05_matching`) |
| 2 | Food provider | Charity matching ranked 5 verified charities with score and reason | ✅ (`05_matching`) |
| 3 | Charity (كلنا ف الخير) | Saw the offer with items, quantity, deadline and 65% match; pressed Accept | ✅ "Accepted – a nearby driver will be assigned" (`08_offer`, `08_accepted`) |
| 4 | System | Delivery job **W2W-DA92861D** created automatically | ✅ (`09_available`) |
| 5 | Driver | Accepted the job; pickup button stayed locked: "the check must pass first" | ✅ (`09_locked`) |
| 6 | Driver | Safety check: 4 °C, packaging good, food fresh → passed | ✅ (`09_check`, `09_passed`) |
| 7 | Driver | Picked up → in transit → delivered | ✅ status timeline complete (`09_transit`, `09_delivered`) |
| 8 | Admin (web) | Donation visible in "Donations & delivery" | ✅ (`10_admin_donations`) |

## 3. Bugs found by testing (all fixed and re-tested)

| # | Found by | Problem | Fix | After |
|---|---|---|---|---|
| 1 | TC-FR6-03 (review of the pickup rule) | Only the app hid the pickup button; the database itself would accept a pickup without a safety check | Trigger `trg_require_safety_check` ([`database/09_pickup_safety.sql`](../database/09_pickup_safety.sql)) | pickup without a passed check is rejected |
| 2 | TC-NFR1-01 | Inventory screen with AI took **2,642 ms**: the decision-tree expression was copied into every place that used it | Demand/sales steps of `v_inventory_ai` made `MATERIALIZED` ([`database/10_perf.sql`](../database/10_perf.sql)) | **98 ms** (27× faster) |
| 3 | TC-CHEF-01 timing | Ask the Chef took **2,811 ms**: the halal check ran on all 12,000 recipes on every search | Stored `halal` flag + cheap text pre-filter (`10_perf.sql`) | **383 ms** (7× faster) |
| 4 | Team testing | After a donation was delivered, the stock still showed the donated food (8 kg − 1 kg waste − 7 kg donated stayed at 7 kg) | Stock is reduced when the driver picks the food up (`database/11_stock_and_charity_rules.sql`); today's delivered donations corrected | TC-FR6-05: 0 kg left |
| 5 | Found while fixing #4 | The same batch could be promised in two donations (e.g. DON-57 and DON-59) | Trigger refuses a donation larger than stock minus what is already promised; the two duplicate test donations were cancelled | TC-FR6-06 |
| 6 | Team testing | 5 of the 6 matched charities were demo records with no app account, so nobody could answer their offers | Matching only lists verified charities that have an account | TC-FR5-03 |
| 7 | Team testing | A charity whose account was still *pending* could accept an offer (profile verified, account not) | Account status now follows the admin's verification; only verified charities with an active account can answer | TC-NFR2-06 |
| 8 | Found while fixing #6 | Charities and branches registered from the app have a city but no coordinates, so matching could never find them | Missing coordinates are filled from the city centre (`database/12_city_location.sql`) | 3 charities now matched |
| 9 | Team testing after the reset | A new branch with no stock showed a forecast of about 500 meals a day – numbers from the training data, not from the branch | Forecast only uses the kinds of food the branch stocked in the last 60 days and returns *not ready* without data (`database/19_forecast_own_data.sql`); the app shows an empty state and an "early estimate" note under 14 days of data | TC-FR2-04, TC-FR2-05 |
| 10 | Team testing | A new food-provider account with no branch showed an endless loading spinner | Onboarding screen creates the organization and first branch (`database/18_onboarding.sql`); staff added by e-mail are linked to their account | TC-ONB-01 – 03 |
| 11 | Team testing | Signed-in account kept switching to the admin account: the app and the admin site stored the login under the same key on the same domain | Separate session keys (`w2w-app-auth`, `w2w-admin-auth`) | re-tested by hand: no switch |
| 12 | Team testing | Changing language or dark mode restarted the app and reloaded the profile | Profile request cached per user | re-tested by hand |

## 4. Load test (NFR 1: 95% of dashboard requests within 3 s with 100 concurrent users)

Requests were sent from a logged-in browser session to the real Supabase REST API, mixing the five main dashboard queries (AI inventory, inventory status, donations, waste analysis, notifications). Three rounds per level.

| Simultaneous requests | Median | 95th percentile | Under 3 s |
|---|---|---|---|
| 1 | 278 ms | 278 ms | 100% |
| 10 | 371 ms | 586 ms | 100% |
| 25 | 697 ms | 1,291 ms | 100% |
| 50 | 1,363 ms | 2,530 ms | 98.7% ✅ |
| 100 | 2,339 ms | 4,291 ms | 68% ❌ |

**Result:** the requirement is met up to about 50 simultaneous requests but **not at 100** on the current setup. Every single query takes 3–100 ms inside the database, so the waiting comes from the request queue: the project runs on Supabase's **free tier** (shared CPU, small connection pool), and all requests came from one browser, which also limits parallel connections. This is a worst case: 100 users rarely press refresh in the same second.
**What would fix it for a real pilot:** a paid Supabase compute size with a bigger pool, caching the dashboard numbers for a few seconds, and repeating the test with a distributed load tool (e.g. k6) from several machines.

## 5. Model evaluation (NFR 5) and explanations (NFR 6)

Every model was evaluated on data it never saw during training:

| Model | Test data | Result | Target | Met |
|---|---|---|---|---|
| Waste-level classifier (XGBoost) | 20% held-out Kaggle set | 89.4% accuracy, macro-F1 0.868 | ≥ 80% (Obj. 2) | ✅ |
| Demand forecaster (XGBoost) | 20% held-out Kaggle set | 12.8% MAPE, R² 0.837 | ≤ 20% (Obj. 4) | ✅ |
| Demand forecaster on **real** Genpact data | last 10 weeks (time split) | 19.2% WAPE at planning level, R² 0.82; 32.6% less over-preparation than "same as last week" | ≤ 20% (Obj. 4), −20% waste (Obj. 1) | ✅ |
| Deployed classifier (Logistic Regression in SQL) | same held-out set | 86.9% accuracy, identical to scikit-learn on 1600/1600 rows | ≥ 80% | ✅ |
| Deployed forecaster (Decision Tree in SQL) | same held-out set | 13.1% MAPE, identical on 1558/1558 rows | ≤ 20% | ✅ |

Explanations shown to users (NFR 6): the charity match shows *why* it was chosen ("needs ready meals; 0.6 km from the branch") and its score parts (need 40 · distance 35 · capacity 25); every stock batch shows its AI risk with the expected leftover; discounts state the reason (days to expiry / AI risk); feature importance for both models is in the notebooks.

## 6. Usability test (NFR 5: 90% record waste within 2 minutes without help)

This needs real people, so it must be run by the team before the presentation. Protocol:
1. Give 10 people (students or restaurant staff) a provider demo account, logged in, on a phone. Say only: *"سجّل إن 3 كيلو طماطم اترموا عشان بايظين"*.
2. Start the timer when they hold the phone; stop it when the waste appears in Reports → Waste analysis.
3. Do not help. Write down the time and whether they needed help.

| Participant | Time (s) | Needed help? | Notes |
|---|---|---|---|
| P1 | | | |
| … | | | |

Pass if at least 9 of 10 finish in ≤ 120 s without help.

## 7. Other checks

- **E-mail (sign-up confirmation and password reset):** sent through the team Gmail (SMTP) with bilingual templates; "Confirm email" is switched on, so a new account cannot log in before confirming; a password-reset e-mail was sent successfully through Gmail on 12 Dec (the app then opens the "set new password" screen from the link).
- **Flutter:** `flutter test` → 12/12 pass (date helpers, Arabic ingredient parser, molokhia not mapped to spinach, ghee ≠ butter, inventory → recipe keywords). The tests also run on every push in GitHub Actions before the APK is built.
- **Availability (NFR 4, 99%)** cannot be measured in one day. The app runs on GitHub Pages and Supabase. Both publish their uptime on status pages, and it should be tracked during the pilot.
- **FR 6, delivery routes:** the app has pickup and drop-off points, pickup deadline, cold-chain note, safety check and a status timeline. Turn-by-turn route optimisation needs a paid maps API (Constraint 4) and is left for future work.
