# Waste2Worth – Food Waste Reduction System

**Phase 3 Report – Implementation and Testing**

Dec 12, 2026 · @Maryam

**Arab Academy for Science, Technology & Maritime Transport**

College of Computing and Information Technology

Course: **SRS – Software Requirements Specification**

Title: **Software Requirements Specification – Food Waste Reduction System**

Submission: Sunday 13 December 2026

**Presented by:**

| Team member | ID |
| --- | --- |
| Bsmala Mohamed Abdulhamid | 241009208 |
| Shrook Alaa Fakhri | 241009250 |
| Mariam Salah Eldeen | 241008727 |
| Omnia Safwat Mohamed Shrif | 242008502 |
| Shimaa Ahmed Mohamed Mahmoud | 241008863 |
| Hassan Mahmoud Hassan | 231008940 |
| Alhussien Mahmoud Hussien | 241009243 |
| Ahmed Esmat | 14101153 |

**Presented to:** Dr. Tamer Abdellatif

---

**Table of Contents**

- [Abstract](#abstract)
- [Chapter 1: Introduction](#chapter-1-introduction)
  - [1.1 Problem](#11-problem)
  - [1.2 Objectives (from Phase 2)](#12-objectives-from-phase-2)
  - [1.3 Phase 3 scope](#13-phase-3-scope)
- [Chapter 2: System architecture](#chapter-2-system-architecture)
- [Chapter 3: Database implementation](#chapter-3-database-implementation)
  - [3.1 Schema](#31-schema)
  - [3.2 Data validation (NFR 3)](#32-data-validation-nfr-3)
  - [3.3 Security (NFR 2)](#33-security-nfr-2)
  - [3.4 Logic in the database](#34-logic-in-the-database)
  - [3.5 Data for team testing](#35-data-for-team-testing)
- [Chapter 4: Mobile application](#chapter-4-mobile-application)
  - [4.1 Sign-up and roles](#41-sign-up-and-roles)
  - [4.2 Food provider](#42-food-provider)
  - [4.3 Charity](#43-charity)
  - [4.4 Driver](#44-driver)
  - [4.5 Language and accessibility](#45-language-and-accessibility)
  - [4.6 Technology](#46-technology)
  - [4.7 Screen redesign after team testing](#47-screen-redesign-after-team-testing)
  - [4.8 User experience across the app](#48-user-experience-across-the-app)
  - [4.9 E-mail confirmation and password reset](#49-e-mail-confirmation-and-password-reset)
  - [4.10 Onboarding for food providers and staff](#410-onboarding-for-food-providers-and-staff)
  - [4.11 Separate sessions for the app and the admin site](#411-separate-sessions-for-the-app-and-the-admin-site)
- [Chapter 5: Admin web dashboard](#chapter-5-admin-web-dashboard)
- [Chapter 6: AI models](#chapter-6-ai-models)
  - [6.1 Data](#61-data)
  - [6.2 Algorithms compared (Kaggle test set, 1,600 rows)](#62-algorithms-compared-kaggle-test-set-1600-rows)
  - [6.3 Validation on real data (Genpact)](#63-validation-on-real-data-genpact)
  - [6.4 Explainability (NFR 6)](#64-explainability-nfr-6)
  - [6.5 Deployment inside the database](#65-deployment-inside-the-database)
  - [6.6 Forecast for a new branch](#66-forecast-for-a-new-branch)
- [Chapter 7: Ask the Chef recipe assistant](#chapter-7-ask-the-chef-recipe-assistant)
- [Chapter 8: User feedback survey](#chapter-8-user-feedback-survey)
  - [8.1 Method](#81-method)
  - [8.2 Findings](#82-findings)
  - [8.3 How the feedback changed the system](#83-how-the-feedback-changed-the-system)
  - [8.4 Limitations](#84-limitations)
- [Chapter 9: Results against the objectives](#chapter-9-results-against-the-objectives)
- [Chapter 10: Testing](#chapter-10-testing)
  - [10.1 Automated test cases](#101-automated-test-cases)
  - [10.2 Live end-to-end test](#102-live-end-to-end-test)
  - [10.3 Defects found and fixed](#103-defects-found-and-fixed)
  - [10.4 Load test (NFR 1)](#104-load-test-nfr-1)
  - [10.5 Model evaluation (NFR 5) and explainability (NFR 6)](#105-model-evaluation-nfr-5-and-explainability-nfr-6)
  - [10.6 Usability test (NFR 5)](#106-usability-test-nfr-5)
  - [10.7 Not tested in this phase](#107-not-tested-in-this-phase)
- [Chapter 11: Deployment](#chapter-11-deployment)
- [Chapter 12: Limitations and future work](#chapter-12-limitations-and-future-work)
- [Chapter 13: Conclusion](#chapter-13-conclusion)
- [Appendix](#appendix)
  - [A. Links](#a-links)
  - [B. Repository structure](#b-repository-structure)
  - [C. Demo accounts](#c-demo-accounts)
  - [D. Screenshots](#d-screenshots)

---

**List of Abbreviations**

| Abbreviation | Stands for |
| --- | --- |
| AI | Artificial Intelligence |
| API | Application Programming Interface |
| APK | Android Package (installable app file) |
| CI | Continuous Integration |
| CO₂e | Carbon dioxide equivalent |
| FR / NFR | Functional / Non-functional Requirement |
| KPI | Key Performance Indicator |
| MAPE | Mean Absolute Percentage Error |
| ML | Machine Learning |
| RLS | Row Level Security |
| RPC | Remote Procedure Call (a database function called by the app) |
| SMTP | Simple Mail Transfer Protocol |
| SQL | Structured Query Language |
| SRS | Software Requirements Specification |
| SUS | System Usability Scale |
| UI / UX | User Interface / User Experience |
| WAPE | Weighted Absolute Percentage Error |

---

## Abstract

Waste2Worth is now a working, deployed system: a Flutter app for food providers, charities and drivers, an admin web dashboard, and a Supabase (PostgreSQL) backend with two AI models running inside the database. Food providers track stock and expiry, see an AI waste-risk level for every batch and a demand forecast, get discount suggestions, and donate surplus food to the best-matching charity. A driver collects it after a mandatory food-safety check. On 456,548 real weekly orders (Genpact dataset), preparing the XGBoost forecast instead of last week's quantity cuts over-preparation by **32.6%**, and the forecast error at planning level is **19.2%** (target ≤ 20%). An 80-person survey shaped the design. After the first round of team testing, the app was redesigned (12 screens, dark mode, offline and error handling), real e-mail confirmation and password reset were added, new food providers set up their organization inside the app, and the AI chef answers in Arabic. **41 of 41** automated test cases pass on the live database, and a live end-to-end test with real accounts passes. One requirement is not fully met: at 100 simultaneous requests only 68% are answered within 3 seconds on the free hosting tier (target 95%).

## Chapter 1: Introduction

Phase 3 turns the Phase 2 design (SRS, ERD, DFD, use case, class and sequence diagrams) into a running system and measures it against the objectives set in Phase 2.

### 1.1 Problem

Restaurants, hotels, supermarkets and households throw away edible food every day while charities need it. The causes are over-preparation, poor tracking of expiry dates and no simple way to hand surplus food to people who need it. Our own survey confirms it: 70% of 80 respondents throw food away at least once a week (Section 8).

### 1.2 Objectives (from Phase 2)

| # | Objective | Where it is evaluated |
| --- | --- | --- |
| 1 | Reduce food waste in participating organizations by 20% | Section 9, real-data simulation |
| 2 | At least 80% accuracy in identifying products most prone to waste | Section 6 |
| 3 | Match at least 90% of eligible donations with suitable charities | Sections 9 and 10 |
| 4 | Demand forecasting error of 20% or less on the test dataset | Section 6 |
| 5 | Monthly report on food waste and its impact per organization | Sections 4, 5 |
| 6 | Reduce the average time to match surplus food with a charity by 20% | Section 9 |

### 1.3 Phase 3 scope

The Phase 3 plan covered seven work packages, all delivered:

1. Database implementation on Supabase (PostgreSQL) with security policies.
2. User feedback questionnaire for students, food providers, doctors, software engineers and general users.
3. Mobile application in Flutter for every role, in English and Egyptian Arabic.
4. AI models for waste risk and demand, trained, evaluated and deployed.
5. Results compared with the objectives, including validation on real data.
6. Testing: functional, security, validation, performance, model evaluation and a live end-to-end test.
7. Deployment: an in-app visual dashboard for users and an external admin website connected to the same database.

Two features were added beyond the plan: an "Ask the Chef" recipe assistant built on 12,000 recipes, and households as a food-provider type.

## Chapter 2: System architecture

The mobile app, the web app and the admin website are thin clients of one Supabase backend, so data, rules and AI predictions are the same everywhere.

&#91;embedded content: system architecture · 3 clients, 1 backend\]

The models are trained offline in Python notebooks, converted to SQL by `export_models_to_sql.py` and run inside PostgreSQL, next to the data they score. No separate model server is needed.

| Layer | Technology |
| --- | --- |
| Mobile and web app | Flutter 3 (Dart), Material 3, fl\_chart |
| Admin website | HTML, JavaScript, Supabase JS, Chart.js |
| Backend | Supabase: PostgreSQL 15+, Auth, PostgREST API, pg\_cron |
| AI | Python, pandas, scikit-learn, XGBoost; models exported to SQL |
| Hosting and CI | GitHub Pages, GitHub Releases, GitHub Actions |

## Chapter 3: Database implementation

The Phase 2 relational schema runs as 25 PostgreSQL tables on Supabase. Business rules, security, the AI models and the scheduled jobs all live in the database, so the app and the admin website share one source of truth and cannot bypass a rule.

### 3.1 Schema

| Area | Tables |
| --- | --- |
| Users and access | role, app\_user, user\_phone\_number, staff |
| Organizations | organization (restaurant, hotel, supermarket, cafeteria, cloud kitchen, household), branch, branch\_phone\_number |
| Food and stock | food\_category, food\_item, inventory, price\_discount |
| Waste and impact | waste\_record, waste\_analysis, analyzed\_in, carbon\_report, composting |
| Forecasting | demand\_forecast |
| Donation and delivery | charity\_profile, donation, donation\_item, donation\_allocation, delivery, delivery\_driver\_phone\_number, food\_safety\_check |
| Alerts | notification |

Changes from the Phase 2 design: passwords are kept by Supabase Auth instead of `app_user`; coordinates were added to branches and charities for matching; `unit_price` on inventory for discounts; `needed_categories` and `beneficiary_capacity` on charities; `actual_quantity` on forecasts to measure error; a CO₂ factor per food category; and two new tables, `food_safety_check` and `notification`.

### 3.2 Data validation (NFR 3)

Every rule is a database constraint, so no client can save invalid data: quantities must be positive, expiry cannot be before the received date, waste cannot be dated in the future, units, statuses and waste reasons come from fixed lists, and e-mail and phone formats are checked.

### 3.3 Security (NFR 2)

Row Level Security is switched on for all 25 tables. Five roles exist: admin, food\_provider, staff, charity and driver. Food providers write only stock, waste and donation data. A charity edits only its own profile and answers only its own offers. A driver updates only deliveries assigned to him. Notifications are visible to their owner only. A sign-up trigger creates the user's profile and never lets anyone register as admin; charities start as *pending* until the admin verifies them.

### 3.4 Logic in the database

| Function or trigger | Requirement | What it does |
| --- | --- | --- |
| `v_inventory_status` | FR 1 | Days to expiry and an alert level (ok, warning, critical, expired) per batch |
| `v_inventory_ai` | FR 2 | Runs both AI models on every batch: predicted demand, expected leftover and waste-risk level |
| `refresh_forecasts()` + pg\_cron | FR 2 | Rebuilds the 7-day demand forecast every night at 03:00, only for the categories and items each branch stocked in the last 60 days |
| `detect_waste_spikes()` + trigger | FR 3 | Flags a day whose waste is above the 30-day mean + 2 standard deviations and notifies providers |
| `suggest_discounts()` | FR 4 | 50% when expiring within 1 day, 30% within 2 days, 25% when the AI risk is High (up to 7 days before expiry), otherwise 15% within 4 days |
| `match_charities()` | FR 5 | Scores verified charities that have an app account out of 100: need for the food category 40, distance 35 (0 points beyond 30 km), capacity 25 |
| City location trigger | FR 5 | Fills missing coordinates of a charity or branch from its city, so app-registered charities can be matched |
| Charity account sync | FR 5, NFR 2 | The account becomes active only when the admin verifies the charity; only then can it answer offers |
| `check_donation_item_safe` | FR 6 | Rejects expired food and food that expires before the pickup deadline |
| `check_donation_item_stock` | FR 1, FR 6 | Rejects a donation larger than the stock left after other open donations |
| `trg_require_safety_check` | FR 6 | Rejects pickup until a food-safety check has passed |
| Allocation and delivery triggers | FR 1, FR 6 | Accepting an offer creates a delivery job; pickup removes the food from stock; delivery status updates the donation and allocation |
| `v_carbon_report`, `v_rescue_impact`, `v_kpis` | FR 7 | Waste, rescued food and CO₂e per branch, category and month |
| handle\_new\_user (sign-up trigger) | FR 1 | Creates the user profile, phone number and, for charities, a pending charity profile from the sign-up form; any requested role except admin is accepted |
| setup\_organization() | FR 1 | Lets a new food provider create its organization and first branch in one step; coordinates come from the city |
| Staff link trigger | FR 1, NFR 2 | Links a staff member added by e-mail to the account with that e-mail, whether it signs up before or after |
| forecast\_week() | FR 2 | The 7-day forecast for one branch, only for the food the branch stocked in the last 60 days; returns not ready when the branch has no data |
| suggest\_recipes(…, p\_arabic) | Chef | Recipe search; in Arabic mode it returns the 104 translated recipes with Arabic names, ingredients and steps |
| admin\_dashboard() | FR 7, NFR 2 | All admin dashboard numbers in one call; refused for any account that is not admin |

### 3.5 Data for team testing

Until 12 December 2026 the live database held demo data: 5 organizations with 7 branches, 6 seeded charities, about 1,400 inventory batches and about 500 waste records. Before the team's own trial, all of it was copied to a backup schema (`backup_20261212`: 28 tables, 21 users) and the working tables were emptied (`database/17_reset_for_testing.sql`). Only reference data was kept: roles, food categories and items, the 12,000 recipes, city locations and the admin account. Everything now in the system was entered by the team through the app. Real charity names in the old demo data were examples only; no agreement with them exists.

## Chapter 4: Mobile application

One Flutter app serves three roles. After sign-up each role lands on its own screens, so a restaurant never sees driver tools and a driver never sees stock. The app builds for Android (APK) and for the web from the same code, and it follows the Google Stitch designs from Phase 2.

### 4.1 Sign-up and roles

A two-step sign-up asks who the user is: **food provider** (restaurants, supermarkets, hotels and cafeterias, and households), **charity** (food banks, care homes, NGOs) or **delivery driver** (volunteers, couriers). The admin role cannot be chosen in the app; it is granted from the database.

### 4.2 Food provider

| Screen | What the user can do | Req. |
| --- | --- | --- |
| Home (in-app dashboard) | Stock in hand, batches near expiry, number of high AI-risk items, waste-spike alert, quick actions | FR 1, 3 |
| Inventory | Every batch with a colour by expiry (green, orange, red), the AI waste risk and expected leftover, filters, one-tap "Record waste" and "Donate" | FR 1, 2 |
| Add stock | Item, batch number, quantity, unit price, received and expiry dates | FR 1 |
| Donate | Choose surplus items, pickup window and notes; the matching screen ranks charities with score and reason | FR 5 |
| Donations | Active and past donations, status of each, total food rescued | FR 6, 7 |
| Reports | Waste by reason (chart) and latest waste records; 7-day demand forecast with the model's test error; smart discount suggestions to approve or reject | FR 2, 4, 7 |
| Branches and staff | Several branches per organization, staff list | FR 1 |
| Ask the Chef | Recipe suggestions from the ingredients the user has (Section 7) | – |
| Notifications and profile | Alerts, language switch, sign-out | FR 3 |

### 4.3 Charity

The charity sees **food offers** with the provider, items, quantity, pickup deadline and match score, and accepts or rejects each one. Accepting creates a delivery job for drivers automatically. The profile sets the food categories the charity needs, its number of beneficiaries and its address; these feed the matching score. A history tab shows donations received and kilograms of food.

### 4.4 Driver

The driver sees open delivery jobs with pickup and drop-off points, quantity and deadline, accepts one, and follows a four-step timeline: scheduled, picked up, in transit, delivered. Before pickup he records a **food-safety check** (temperature, packaging, food condition). The pickup button stays locked until the check passes, and the database enforces the same rule.

### 4.5 Language and accessibility

The whole interface is available in English and in **Egyptian Arabic** with right-to-left layout, chosen on the login screen or in the profile and remembered on the device. Survey respondents wrote in Egyptian Arabic, so the Arabic texts use everyday wording (for example "زوّد مخزن", "فاضل يوم") rather than formal Arabic.

### 4.6 Technology

Flutter 3 with Material 3, `supabase_flutter` for authentication and data, `fl_chart` for charts, Google Fonts (Plus Jakarta Sans, Epilogue, Cairo for Arabic) and `shared_preferences` for settings.

### 4.7 Screen redesign after team testing

The first team trial showed that the screens worked but were hard to read quickly. Twelve screens were redesigned around one design system (colours, spacing, 16 px corners, one icon set) so each screen answers its main question at a glance.

| Screen | What changed |
| --- | --- |
| Login and register | Branded header, clear role choice, inline validation, readable error messages |
| Dashboard | KPI cards with trends, AI action center with reasons, 7-day forecast, waste trend, expiry timeline, day / week / month filter |
| Inventory | Most urgent batches first, AI risk on every card, quick actions (donate, discount, record waste) |
| Add stock | Search items in Arabic or English, validated quantities and dates |
| Donations | Tracking timeline: offered → accepted → picked up → in transit → delivered |
| Charity matching | Score out of 100 with the reason for each charity |
| Driver | Mission card with pickup point, deadline and drop-off |
| Food safety | Checklist (temperature, packaging, food condition); pickup unlocks only after it passes |
| Ask the Chef | Chat layout with recipe cards; answers in Arabic or English |
| Smart discounts | Each suggestion states its reason (days to expiry or AI risk) |
| Reports | Filters, readable charts and CSV export |
| Notifications and profile | Grouped notifications; settings for language, theme and text size |

### 4.8 User experience across the app

| Improvement | How it works |
| --- | --- |
| Dark mode | Every colour comes from one set of design tokens with a light and a dark value |
| Loading | Skeleton placeholders instead of spinners |
| Empty states | An icon, one sentence and the next action, e.g. "Add your first batch" |
| Errors | Plain-language messages with a Retry button |
| Offline | A banner appears when the connection drops; the screen reloads when it returns |
| Motion and haptics | Short fade and press animations; light vibration on success or error |
| Bottom sheets | Quick edits (record waste, change quantity) without leaving the screen |
| Arabic and English | Full right-to-left layout in Arabic; switching language or theme keeps the open screen |
| Accessibility | Screen-reader labels on icons and buttons; adjustable text size |
| Performance | Hidden tabs reload only when opened; repeated queries are cached |

### 4.9 E-mail confirmation and password reset

A new account must confirm its e-mail before the first login. Confirmation and password-reset e-mails are sent through the team's Gmail account (SMTP) with templates in Arabic and English. The link opens the web app; a reset link opens a "Set new password" screen. A user who did not receive the e-mail can resend it from the app. Sending is limited to 30 e-mails per hour on this setup.

### 4.10 Onboarding for food providers and staff

A new food-provider account has no organization yet. Instead of an empty dashboard, the app opens a setup screen: organization name and type, first branch, city, street and phone. One database call (`setup_organization`) creates both, and the branch gets its map position from the city. The owner can then add staff by name, job and e-mail. When that staff member signs up with the same e-mail, the account is linked to the branch automatically; until then the staff member sees a waiting screen. Each account sees only the branches it owns or works in.

### 4.11 Separate sessions for the app and the admin site

The web app and the admin dashboard are on the same domain. Both first stored the login in the same browser key, so logging into one replaced the account in the other. Each now keeps its own session (`w2w-app-auth` and `w2w-admin-auth`).

## Chapter 5: Admin web dashboard

The admin works from an external website at https://2nsary.github.io/waste2worth/admin/, connected live to the same database as the app. Only accounts with the admin role can open it; the page checks the role and Row Level Security enforces it again on every query.

| Page | Content | Req. |
| --- | --- | --- |
| Overview | Executive summary in sentences, KPIs (waste, food rescued, CO₂e avoided, batches expiring within 3 days, verified charities, open donations), waste vs. rescued per day, top alerts, stock and waste by category, root causes, donation pipeline, AI at a glance | FR 3, FR 7, Obj. 5 |
| AI performance | How a prediction reaches the user (Python → SQL → app); algorithm comparison for both models against their targets; real-data validation on Genpact; feature importance; live distribution of AI risk, match scores and discount decisions; model cards | NFR 5, NFR 6, Obj. 2, 4 |
| Alerts | Waste spikes, late pickups, stuck deliveries, expired stock not yet recorded as waste, charities waiting for verification and a forecast job that did not run; most urgent first, each linked to its page | FR 3 |
| Organizations and branches | Waste vs. rescued per branch with rescue rate; searchable, sortable branch table | FR 1, FR 7 |
| Donations and delivery | Donations per day, offer → acceptance → delivery funnel, every donation with late pickups highlighted | FR 5, FR 6 |
| Environment | CO₂e avoided and lost by food category, cumulative food rescued | FR 7, Obj. 5 |
| Charities | Registration number, city, capacity, needed food; the admin verifies or rejects each charity | FR 5 |
| Users | Change a user's role or status (active, pending, suspended) | NFR 2 |
| Activity log | Latest actions across the platform | NFR 2 |
| System health | Green / red checks (last forecast refresh, model versions and accuracy, forecasts with known actual demand) and live record counts | NFR 4 |
| Export center | CSV download of each table; printable report saved as PDF | FR 7 |

Every page has the same filters (period, organization, city), works in Arabic and English, and adapts to phone, tablet and desktop. All numbers come from one database call, `admin_dashboard()`, which refuses any account that is not admin.

The website is built with HTML, Supabase JS and Chart.js, and it has the same English and Egyptian Arabic switch as the app. The landing page at https://2nsary.github.io/waste2worth/ links to the web app, the admin dashboard and the Android APK.

## Chapter 6: AI models

Two models drive FR 2: a **waste-risk classifier** (Low, Medium, High) and a **daily demand forecaster**. Both beat their Phase 2 targets on held-out data, and the forecaster was validated again on real data from a meal-delivery company.

### 6.1 Data

| Dataset | Size | Use |
| --- | --- | --- |
| Kaggle *AI-Powered Food Waste Management Dataset v1* | 8,000 rows, 16 columns (synthetic) | Train and test both models; 80/20 split (6,400 / 1,600) |
| Genpact *Food Demand Forecasting* | 456,548 real weekly orders: 145 weeks, 77 centres, 51 meals | Validate the forecaster on real data; trained on weeks 1–135, tested on the last 10 weeks |

Columns that describe the outcome (waste quantity, waste reason, donation made) are never used as inputs, and the forecaster only uses what is known before the day starts, so no information leaks from the answer into the model.

### 6.2 Algorithms compared (Kaggle test set, 1,600 rows)

| Waste-risk classifier | Accuracy | Macro-F1 |
| --- | --- | --- |
| **XGBoost** | **89.4%** | **0.868** |
| Random Forest | 87.5% | 0.846 |
| Logistic Regression | 86.9% | 0.834 |
| Decision Tree | 85.2% | 0.816 |

| Demand forecaster | MAPE | R² |
| --- | --- | --- |
| **XGBoost** | **12.8%** | **0.837** |
| Random Forest | 13.1% | 0.831 |
| Decision Tree | 13.1% | 0.824 |
| Linear Regression | 14.1% | 0.827 |

XGBoost is best on both tasks: 89.4% accuracy against the 80% target (Objective 2), confirmed by 5-fold cross-validation (89.4%), and 12.8% error against the 20% target (Objective 4).

### 6.3 Validation on real data (Genpact)

| Model | Item-level WAPE | Planning-level WAPE | R² | Over-prepared | Shortage |
| --- | --- | --- | --- | --- | --- |
| Same as last week (common practice) | 34.8% | 22.6% | 0.76 | 18.1% | 16.7% |
| Moving average, 4 weeks | 35.9% | 24.0% | 0.66 | 20.1% | 15.8% |
| Linear Regression | 35.7% | 23.2% | 0.78 | 19.2% | 16.5% |
| Random Forest | 29.9% | 19.2% | 0.75 | 16.5% | 13.4% |
| **XGBoost** | **29.6%** | **19.2%** | **0.82** | **12.2%** | 17.4% |

WAPE is the total absolute error divided by total demand. *Planning level* is one food category in one centre in one week, the level at which a kitchen buys ingredients. At that level XGBoost reaches 19.2% (target ≤ 20%). A single meal in a single week is noisier (29.6%), but XGBoost still beats every baseline there. Preparing the XGBoost forecast instead of last week's quantity cuts over-preparation from 18.1% to 12.2% of demand, **32.6% less potential waste**, with shortage almost unchanged (+0.7 points).

The data is weekly, not daily, so the real-data result confirms the method rather than the exact daily figures used in the app.

### 6.4 Explainability (NFR 6)

- Waste risk depends mostly on **remaining stock** (importance 0.46), then shelf life and units sold.
- Demand on the Kaggle data depends mostly on **business type**, then weather and promotions; on the real data, on recent orders, e-mail promotions, price changes and homepage featuring. This supports the discount feature (FR 4).
- In the app, every AI output carries its reason: the expected leftover beside each risk level, the score parts and a sentence for each charity match, the days to expiry or AI risk behind each discount, and the test error beside each forecast.

### 6.5 Deployment inside the database

The models run as SQL functions, so the app gets predictions with no extra server. `export_models_to_sql.py` converts a trained model into SQL: the Logistic Regression classifier (86.9% accuracy) becomes a softmax formula and the Decision Tree forecaster (13.1% MAPE) becomes nested CASE rules. The SQL versions give **exactly the same predictions** as scikit-learn on the whole test sets (1,600 of 1,600 and 1,558 of 1,558). These two were chosen over XGBoost because they translate exactly into SQL and stay readable; XGBoost's hundreds of trees would make the function too large. Both still meet their targets. A pg\_cron job rebuilds the 7-day forecast every night at 03:00.

### 6.6 Forecast for a new branch

During team testing, a brand-new branch with no stock showed a forecast of about 500 meals a day. The model had filled every food category with averages from the training data, which is not useful to a real branch. The forecast now covers only the categories and items the branch itself stocked in the last 60 days (`database/19_forecast_own_data.sql`). A branch with no data sees a message that there is not enough data yet instead of numbers, and until it has 14 days of its own records the forecast is marked as an early estimate. Tests TC-FR2-04 and TC-FR2-05 check both cases.

## Chapter 7: Ask the Chef recipe assistant

"Ask the Chef" answers the question every household and kitchen has before throwing food away: *what can I cook with what I have?* The user types what is in the kitchen, in Arabic or English (for example "عندي بيض وطماطم وجبنة"), and gets recipes ranked by how much of each recipe they already have, with the missing ingredients listed.

- **Data:** the 12,000 most popular food.com recipes from the Hugging Face dataset *retrieval-cook-50k*, loaded into the `recipe` table.
- **Halal by default:** recipes containing pork or alcohol are hidden; 9,460 recipes remain.
- **Arabic understanding:** an ingredient parser maps Egyptian words to recipe keywords (سمنة → ghee, not butter). Egyptian dishes missing from the dataset, such as molokhia, are reported as not supported instead of being replaced by a wrong ingredient.
- **Answers in Arabic:** 104 recipes were translated into Arabic (name, ingredients and steps), including Egyptian home dishes such as shakshouka and baba ganoush. When the app is in Arabic, the chef suggests only these translated recipes, so the user never gets an English recipe in an Arabic chat.
- **Ranking:** ingredients covered (weight 3), share of the recipe covered, number of missing ingredients (penalty) and the recipe's rating; basic pantry items such as salt and oil are not counted as missing.
- **Filters:** quick (30 minutes or less), breakfast, main dish, dessert and vegetarian.
- **Use what is expiring:** one tap fills the question with the provider's batches that expire soonest, linking the chatbot to waste reduction. Expired items are never suggested, and every answer reminds the user to check that food is still safe.
- **Speed:** a search across all recipes takes 383 ms in the database (Section 10).

## Chapter 8: User feedback survey

80 people answered our questionnaire. They rated the app idea 4.1 out of 5, and 77.5% would donate surplus food if pickup were organised. Their main concern, food safety (57.5%), changed how donations work.

### 8.1 Method

A bilingual (English and Egyptian Arabic) Google Form with 15 questions on 4 pages, about 2 minutes long, shared by the team on social media and university groups. Answers are anonymous. Analysis: `feedback/survey_analysis.ipynb`.

| Group | Respondents | Share |
| --- | --- | --- |
| Students | 56 | 70% |
| Other users | 14 | 17.5% |
| Doctors and healthcare | 5 | 6.3% |
| Software engineers and IT | 3 | 3.8% |
| Food business | 1 | 1.3% |
| Charity or volunteer | 1 | 1.3% |

### 8.2 Findings

- **Waste is frequent:** 70% throw food away at least once a week (16% daily). The top reasons are low demand or nobody ate it (50%), cooking or buying too much (41%) and expiry before use (39%), which match demand forecasting (FR 2) and expiry alerts (FR 1).
- **The idea is wanted:** usefulness 4.1 / 5, with 72.5% giving 4 or 5. The most wanted features are expiry alerts (62.5%), demand forecasting (57.5%) and charity matching (52.5%), the three core features of the system.
- **Donation is welcome:** 77.5% would donate if pickup is organised, and 97.5% would or might.
- **Environmental impact matters:** 4.0 / 5 (FR 7).
- **Trust must be earned:** trust in AI suggestions is 3.4 / 5. The biggest concerns are food safety (57.5%), time needed (25%), privacy (24%) and cost (24%).
- **Professionals are more positive:** doctors, engineers, food business and charity respondents (n = 10) rated usefulness 4.6 and 90% would donate; students rated it 4.0 and 79% would donate.

### 8.3 How the feedback changed the system

| Feedback | Change |
| --- | --- |
| Food safety is the top concern (57.5%) | The database blocks expired food and food expiring before pickup; a safety check is required before pickup; the chef never suggests expired items |
| Moderate trust in AI (3.4 / 5) | Every AI output shows its reason (Section 6.4) |
| "Takes too much time" (25%) | Record waste in one sheet, one-tap Donate from any stock card, example chips in the chatbot |
| Expiry alerts are the top feature | Expiry alerts open the Home and Inventory screens; waste-spike notifications |
| Respondents write in Egyptian Arabic | Full Egyptian Arabic interface, right to left |

### 8.4 Limitations

The sample is a convenience sample in which 70% are students aged 18–24. Food businesses and charities gave one answer each, so business-side results cannot be generalised; interviews with restaurants and charities should be part of a pilot.

## Chapter 9: Results against the objectives

Objectives 2 and 4 are met on held-out test data, Objective 1 is supported by a simulation on real data, and Objectives 3 and 5 are met inside the system. Objective 6 needs a pilot with real organizations to be measured.

| # | Objective | Target | Result | Status |
| --- | --- | --- | --- | --- |
| 1 | Reduce food waste | − 20% | Over-preparation 18.1% → 12.2% of demand on 10 weeks of real Genpact orders: **− 32.6%** potential waste | Supported (simulation) |
| 2 | Identify waste-prone products | ≥ 80% accuracy | **89.4%** (XGBoost); 86.9% for the model deployed in the app | Met |
| 3 | Match eligible donations with charities | ≥ 90% | **58 of 58** donations in the system (not counting 2 cancelled test duplicates) had at least one verified charity with an app account to offer them to (100%); 56 were allocated and 55 delivered, the rest still open | Met on demo data |
| 4 | Demand forecast error | ≤ 20% | **12.8%** MAPE (Kaggle test set); **19.2%** WAPE at planning level on real data | Met |
| 5 | Monthly waste and impact report per organization | Monthly report | Admin overview and views report waste, rescued food and CO₂e per branch, category and month | Met (feature) |
| 6 | Cut time to match surplus with a charity | − 20% | Matching is automatic: ranking all charities takes 6 ms, and the provider chooses with one tap. No baseline of the manual process was measured | To be measured in a pilot |

**How to read Objective 1.** The 32.6% comes from a simulation: on real weekly orders, we compared preparing the model's forecast with preparing last week's quantity and measured how much more was prepared than ordered. It shows the size of the saving the forecaster can bring; the real reduction must be measured in participating organizations during a pilot.

**How to read Objective 3.** The donations in the system are demo data plus the donations made during testing, so the figure proves that matching works end to end, not that 90% of real surplus in a city will be matched. That depends on how many verified charities join.

## Chapter 10: Testing

All 41 automated test cases, all 12 unit tests and a live end-to-end test with real accounts pass. Testing found twelve defects: three by the automated tests and nine during the team's own testing. All were fixed and re-tested. One requirement, NFR 1 at 100 simultaneous requests, is not met on the free hosting tier. All tests ran on 12 December 2026 against the live system.

| Area | Result |
| --- | --- |
| Automated test cases (FR 1–7, NFR 1–3, sign-up, onboarding, chef) | 41 / 41 pass |
| Live end-to-end test, real accounts for each role | Pass |
| Flutter unit tests | 12 / 12 pass |
| Deployed models vs. scikit-learn | 100% identical predictions |
| Load test, 100 simultaneous requests (NFR 1) | 68% within 3 s (target 95%): not met |
| Usability test (NFR 5) | Protocol ready; to be run with users |

### 10.1 Automated test cases

`testing/run_tests.sql` is self-contained. It creates its own test accounts through the real sign-up trigger, an organization and branch through `setup_organization`, a verified charity, a driver, stock and 10 days of waste history. Every case runs on that data, and at the end the whole suite is rolled back. After the run, 0 test users and 0 test organizations were left, and the team's real accounts were untouched. Security cases act as the test charity, driver or provider with Row Level Security applied. The suite was first run with 31 cases on the demo data (all passed) and again with 41 cases on 12 December 2026 after the data reset; the table shows the second run. Raw output: `testing/results_2026-12-12_v2.json`.

| ID | Req. | Test case | Expected | Actual | Result |
| --- | --- | --- | --- | --- | --- |
| TC-AUTH-01 (new) | FR 1 | Sign-up creates the profile, phone number and charity profile (email confirmation on) | provider + pending charity + 2 phones + charity "TC Food Bank" | 1 provider, 1 pending charity, 2 phones, charity "TC Food Bank" | Pass |
| TC-AUTH-02 (new) | NFR 2 | Someone signs up asking for the admin role | gets food\_provider, not admin | food\_provider | Pass |
| TC-ONB-01 (new) | FR 1 | A new food provider creates its organization and first branch | owner = provider, location from city, 1 phone | owner + location true, 1 phone | Pass |
| TC-ONB-02 (new) | NFR 2 | A driver account tries to create an organization | rejected | rejected | Pass |
| TC-ONB-03 (new) | FR 1 | Staff added by email are linked to their account (signed up before and after) | 2 linked | 2 linked | Pass |
| TC-FR1-01 | FR 1 | Stock whose expiry date is before its received date | rejected | rejected (check constraint) | Pass |
| TC-FR1-02 | FR 1 | Expiry alert for stock expiring tomorrow / expired yesterday | critical / expired | critical / expired | Pass |
| TC-FR1-03 (new) | FR 1 | The same batch number twice in one branch | rejected | rejected (duplicate batch) | Pass |
| TC-FR2-01 | FR 2 | Waste-risk model returns a class with probabilities that sum to 1 | Low/Medium/High, sum = 1 | High, sum = 1.000000 | Pass |
| TC-FR2-02 | FR 2 | Nightly 7-day demand forecast is written by the deployed model | rows > 0, all dt-v1 | 7 rows for the test branch, 7 dt-v1 | Pass |
| TC-FR2-03 | FR 2 | Every stock batch gets an AI waste-risk level | 0 batches without a level | 0 of 1 without a level | Pass |
| TC-FR2-04 (new) | FR 2 | A new branch with no stock gets no made-up forecast | ready = false, 0 days | ready = false, 0 days | Pass |
| TC-FR2-05 (new) | FR 2 | After stock is added the forecast covers only the kinds of food the branch stocks | ready, 7 days, only Prepared Food | ready = true, 7 days, 0 other categories | Pass |
| TC-FR3-01 | FR 3 | A sudden 400 kg waste record (usual: 4–6 kg a day) is flagged as a spike and notified | spike detected + notification | spike rows: 1, notifications: 4 | Pass |
| TC-FR4-01 | FR 4 | Stock expiring tomorrow gets a suggested discount | 50%, suggested | 50%, suggested | Pass |
| TC-FR5-01 | FR 5 | Charity matching returns only verified charities with a 0–100 score | only verified, scores 0–100 | 1 charities, only verified = true | Pass |
| TC-FR5-02 | FR 5 | Unverified (pending) charities never appear in the matches | 0 unverified in results | 0 unverified in results (1 unverified exist) | Pass |
| TC-FR5-03 | FR 5 | Charities without an app account are not offered donations | 0 in results | 0 without an account in results | Pass |
| TC-FR6-01 | FR 6 | Donating food that has already expired | rejected by the database | rejected: Expired food cannot be donated (batch expired on 2026-12-11) | Pass |
| TC-FR6-02 | FR 6 | Charity accepts an offer → a delivery job is created automatically | delivery scheduled | delivery scheduled | Pass |
| TC-FR6-03 | FR 6 | Driver tries to pick up before a food-safety check | rejected | rejected | Pass |
| TC-FR6-04 | FR 6 | After a passed check the delivery goes picked up → in transit → delivered; donation and allocation follow | delivered / completed | delivered / completed | Pass |
| TC-FR6-05 | FR 6 | 8 kg in stock, 1 kg wasted, 7 kg donated and delivered → stock left | 0 kg | 0.00 kg | Pass |
| TC-FR6-06 | FR 6 | The same batch is promised again in a second donation | rejected | rejected | Pass |
| TC-FR7-01 | FR 7 | Admin dashboard reports waste and CO₂e for the whole platform, never negative | waste ≥ test waste (45 kg), CO₂e ≥ 0 | waste 51.00 kg, CO₂e wasted 204.0 kg | Pass |
| TC-FR7-02 | FR 7 | Admin KPI view returns the live totals | 1 row | 1 row(s) | Pass |
| TC-CHEF-01 | Chef | "I have eggs, tomatoes and cheese" (English) returns halal recipes | ≥ 1 recipe, 0 non-halal | 8 recipes, 0 non-halal | Pass |
| TC-CHEF-02 (new) | Chef | "عندي بيض وطماطم" in Arabic returns translated recipes only | ≥ 1 recipe, all in Arabic | 8 recipes, 0 not in Arabic | Pass |
| TC-NFR1-01 | NFR 1 | Inventory screen query with both AI models | < 3000 ms | 37 ms | Pass |
| TC-NFR1-02 | NFR 1 | Restaurant dashboard (KPIs, charts, AI) | < 3000 ms | 5 ms | Pass |
| TC-NFR1-03 | NFR 1 | Ask the Chef answer (search in 12,000 recipes) | < 3000 ms | 389 ms | Pass |
| TC-NFR2-01 | NFR 2 | A charity account tries to add stock to a restaurant | blocked | blocked by RLS | Pass |
| TC-NFR2-02 | NFR 2 | A user tries to make himself admin | blocked | blocked by RLS | Pass |
| TC-NFR2-03 | NFR 2 | A driver tries to reject a charity's donation offer | blocked (0 rows) | blocked (0 rows) | Pass |
| TC-NFR2-04 | NFR 2 | A visitor who is not logged in reads the users table | 0 rows | 0 rows visible | Pass |
| TC-NFR2-05 | NFR 2 | Row Level Security is switched on for every table | 0 tables without RLS | 0 tables without RLS | Pass |
| TC-NFR2-06 | NFR 2 | A charity whose account is pending tries to accept an offer | blocked (0 rows) | blocked (0 rows) | Pass |
| TC-NFR2-07 (new) | NFR 2 | A restaurant account opens the platform (admin) dashboard | blocked | blocked | Pass |
| TC-NFR3-01 | NFR 3 | Waste record with a negative quantity | rejected | rejected | Pass |
| TC-NFR3-02 | NFR 3 | Waste record dated in the future | rejected | rejected | Pass |
| TC-NFR3-03 | NFR 3 | Charity e-mail without a valid format | rejected | rejected | Pass |

### 10.2 Live end-to-end test

This test was run on the demo data before the reset; the same flow is now also covered automatically by TC-FR5 and TC-FR6.

Each step was done in the deployed app with a separate real account.

1. **Food provider** (Cairo Cloud Kitchen) selected Koshari meals and rice with chicken expiring the next day and created donation DON-59: 55.9 kg, pickup within 6 hours.
2. The matching screen ranked 5 verified charities with score and reason.
3. **Charity** (كلنا ف الخير) saw the offer with a 65% match and accepted it.
4. The system created delivery job W2W-DA92861D automatically.
5. **Driver** accepted the job; the pickup button stayed locked with "the check must pass first".
6. The driver recorded a safety check (4 °C, packaging good, food fresh), which passed.
7. The driver moved the job to picked up, in transit and delivered.
8. **Admin** saw the donation in "Donations and delivery" on the website.

### 10.3 Defects found and fixed

| # | Found by | Problem | Fix | Result |
| --- | --- | --- | --- | --- |
| 1 | TC-FR6-03 | Only the app hid the pickup button; the database would accept a pickup without a safety check | Trigger `trg_require_safety_check` | Pickup without a passed check is rejected |
| 2 | TC-NFR1-01 | The AI inventory query took 2,642 ms because the decision-tree formula was copied into every place that used it | Materialised the demand and sales steps of `v_inventory_ai` | 96 ms, 27× faster |
| 3 | TC-CHEF-01 timing | Ask the Chef took 2,811 ms because the halal check ran on all 12,000 recipes each time | Stored halal flag and a text pre-filter | 358 ms, 8× faster |
| 4 | Team testing | Stock did not go down after a donation was delivered: 8 kg − 1 kg waste − 7 kg donated still showed 7 kg | Stock is reduced when the driver picks the food up; that day's delivered donations corrected | TC-FR6-05: 0 kg left |
| 5 | Found while fixing #4 | The same batch could be promised in two donations | Trigger refuses more than stock minus what is already promised; two duplicate test donations cancelled | TC-FR6-06 |
| 6 | Team testing | 5 of 6 matched charities were demo records without an app account, so nobody could answer their offers | Matching lists only verified charities with an account | TC-FR5-03 |
| 7 | Team testing | A charity whose account was still pending could accept an offer (profile verified, account not) | Account status follows the admin's verification; only verified charities with an active account can answer | TC-NFR2-06 |
| 8 | Found while fixing #6 | Charities and branches registered in the app had a city but no coordinates, so matching could not find them | Missing coordinates filled from the city centre | 3 charities matched |
| 9 | Team testing | A new branch with no stock showed a forecast of about 500 meals a day, taken from the training data | Forecast only for the food the branch stocked in the last 60 days; "not enough data" state; early-estimate note under 14 days | TC-FR2-04, TC-FR2-05 |
| 10 | Team testing | A new food-provider account with no branch showed an endless loading spinner | Setup screen for the organization and first branch; staff linked by e-mail | TC-ONB-01 to 03 |
| 11 | Team testing | The signed-in account kept switching to the admin account, because the app and the admin site shared one login key on the same domain | Separate session keys for the app and the admin site | Re-tested by hand: no switch |
| 12 | Team testing | Changing language or dark mode restarted the app and reloaded the profile | Profile loaded once per user and kept | Re-tested by hand: open screen kept |

### 10.4 Load test (NFR 1)

NFR 1 asks that 95% of dashboard requests answer within 3 seconds with 100 concurrent users. Requests were sent from a logged-in browser session to the live API, mixing the five main dashboard queries, three rounds per level.

&#91;embedded content: load test on the live system · 12 Dec 2026 · testing/README.md\]

The requirement holds up to 50 simultaneous requests (98.7% within 3 s) but not at 100 (68%). Each query takes 3–100 ms inside the database, so the delay is queueing: the project runs on Supabase's free tier (shared CPU, small connection pool), and one browser sent all requests. For a pilot: a paid compute size with a larger pool, caching the dashboard figures for a few seconds, and a repeat test with a distributed tool such as k6.

### 10.5 Model evaluation (NFR 5) and explainability (NFR 6)

Every model was evaluated on data it never saw in training and met its threshold before deployment (Section 6): 89.4% accuracy (target 80%), 12.8% MAPE and 19.2% planning-level WAPE on real data (target 20%), and the deployed SQL models match scikit-learn exactly. Every recommendation shows its reason (Section 6.4).

### 10.6 Usability test (NFR 5)

NFR 5 needs 90% of test users to record food waste within 2 minutes without help. The protocol: 10 participants, a logged-in provider account on a phone, one instruction ("سجّل إن 3 كيلو طماطم اترموا عشان بايظين"), time from first touch until the record appears in Reports, no help given. It passes if at least 9 of 10 finish within 120 seconds. The team fills in the table below during the session.

| Participant | Role (student / restaurant staff) | Time (s) | Needed help? | Finished ≤ 120 s? | Notes |
| --- | --- | --- | --- | --- | --- |
| P1 |  |  |  |  |  |
| P2 |  |  |  |  |  |
| P3 |  |  |  |  |  |
| P4 |  |  |  |  |  |
| P5 |  |  |  |  |  |
| P6 |  |  |  |  |  |
| P7 |  |  |  |  |  |
| P8 |  |  |  |  |  |
| P9 |  |  |  |  |  |
| P10 |  |  |  |  |  |

Result: \_\_ of 10 finished within 120 seconds without help (target: at least 9).

### 10.7 Not tested in this phase

- **Availability (NFR 4, 99%)** needs weeks of monitoring; the hosting providers (GitHub Pages, Supabase) publish their uptime and it should be tracked during the pilot.
- **Route optimisation (FR 6)** is not implemented: the driver gets pickup and drop-off points, deadline, cold-chain note, safety check and status timeline, but no computed route, because routing needs a paid maps API (Constraint 4).

## Chapter 11: Deployment

Everything is live and free to run: every push to GitHub tests and publishes the app automatically.

| Part | Where it runs | Address |
| --- | --- | --- |
| Database, authentication, AI functions, nightly job | Supabase (PostgreSQL), region Europe | project `waste2worth` |
| Web version of the app | GitHub Pages | https://2nsary.github.io/waste2worth/app/ |
| Admin dashboard | GitHub Pages | https://2nsary.github.io/waste2worth/admin/ |
| Landing page with all links | GitHub Pages | https://2nsary.github.io/waste2worth/ |
| Android app (APK) | GitHub Releases, tag `apk-latest` | linked from the landing page |
| Source code and documentation | GitHub | https://github.com/2nsary/waste2worth |

**Continuous integration.** Two GitHub Actions workflows run on every push. The mobile workflow runs `flutter analyze` and the unit tests, builds the release APK and publishes it. The pages workflow builds the Flutter web app and deploys it together with the admin website.

**Configuration.** The app holds only the Supabase project address and its publishable key; everything sensitive is protected by Row Level Security in the database. E-mail confirmation is switched on: e-mails are sent through the team's Gmail account (SMTP) with Arabic and English templates, and the links return to the web app.

**Database setup** is reproducible: running the scripts in `database/` in the order listed in `database/README.md` rebuilds the schema, security, views, AI functions, recipes and demo data.

## Chapter 12: Limitations and future work

| Limitation | Effect | Next step |
| --- | --- | --- |
| Models trained on a synthetic dataset (Kaggle) | Accuracy on real stock may differ | Retrain on each organization's own waste and sales records after a few months of use |
| Real-data validation is weekly (Genpact) | Confirms the method, not the daily figures | Collect daily data during a pilot |
| Deployed models are simpler than the best ones | 86.9% instead of 89.4% accuracy; 13.1% instead of 12.8% error | Serve XGBoost from a small model service, or a database extension, when needed |
| Free hosting tier | 68% of requests within 3 s at 100 simultaneous requests | Paid compute, caching, distributed load test |
| No route optimisation | Drivers get points and deadlines, not a computed route | Add a maps API (Google Maps or OpenRouteService) |
| Survey mostly students (70%) | Business-side needs are under-represented | Interviews with restaurants, supermarkets and charities |
| Objectives 1 and 6 measured by simulation or not yet | Real waste reduction and matching time are unproven | Pilot with 2–3 organizations for three months, as planned in Phase 2 |
| Recipes come from an English dataset; 104 are translated to Arabic | Arabic users get a smaller choice; dishes such as molokhia are missing | Translate more recipes and add a curated set of Egyptian dishes |
| Usability and availability not yet measured | NFR 4 and the usability part of NFR 5 are open | Run the usability session (Section 10.6) and monitor uptime during the pilot |
| Read access is open to every logged-in user (pilot scope) | Writes are restricted, but any logged-in account could read other organizations' data through the API | Limit reads to the user's own organization, its matched charities and assigned deliveries before a public launch |
| E-mails sent from a Gmail account | At most 30 e-mails an hour; may land in spam | Own domain with an e-mail service (SPF and DKIM set up) |
| No app deep links | Confirmation and reset links open the web app, not the installed Android app | Add Android App Links |
| Forecast learns from the training data, not yet from each branch | A new branch gets an early estimate for its first 14 days | Record sales in the app and retrain per branch |

## Chapter 13: Conclusion

Waste2Worth moved from design to a deployed system in Phase 3. Food providers, charities, drivers and the admin each have working screens on one shared, secured database; two AI models run inside that database and meet their accuracy and error targets on held-out data; and on real orders the forecaster would cut over-preparation by about a third. Safety rules found important by users are enforced by the database itself, and the system passes all 41 automated tests and the end-to-end test. The team's own trial led to a clearer, bilingual app with dark mode, real e-mail confirmation, in-app onboarding for new organizations and an Arabic-speaking chef. What remains is a pilot with real organizations: it would measure the real waste reduction and matching time, retrain the models on real data, and run on hosting sized for 100 concurrent users.

## Appendix

### A. Links

| Item | Link |
| --- | --- |
| Landing page (app, admin, APK) | https://2nsary.github.io/waste2worth/ |
| Web app | https://2nsary.github.io/waste2worth/app/ |
| Admin dashboard | https://2nsary.github.io/waste2worth/admin/ |
| Source code | https://github.com/2nsary/waste2worth |
| Explainer video (3:12, Egyptian Arabic voice-over, every role) | `docs/phase3/explainer/Waste2Worth_Explainer_9x16.mp4` |
| Promotional video (37 s) | `docs/phase3/ad/Waste2Worth_Ad_9x16.mp4` |
| Survey form | https://docs.google.com/forms/d/e/1FAIpQLSemjeU8ecFIVsPYX6Q0xWnqPmEDrqixYUcuRmDpw-0ifRfdCA/viewform |

### B. Repository structure

| Folder | Contents |
| --- | --- |
| `database/` | SQL scripts 01–10: schema, security, views, seed data, workflows, recipes, AI models, AI integration, pickup safety, performance |
| `mobile/` | Flutter app (provider, charity and driver screens), unit tests |
| `admin-web/` | Landing page and admin dashboard |
| `ml/` | Datasets, notebooks (Kaggle and Genpact), model export script, results and charts |
| `feedback/` | Form script, 80 anonymous responses, analysis notebook and charts |
| `testing/` | Automated test script, results file, testing report |
| `docs/phase2/`, `docs/phase3/` | Phase 2 report; Phase 3 results, screenshots and videos |
| `.github/workflows/` | CI: tests, APK build, web deployment |
| `PLAN.md` | Phase 3 task list, ticked as each task was finished |

### C. Demo accounts

After the data reset, only the admin account was kept; the team created its own food-provider, charity and driver accounts through the app. Their e-mails and passwords are kept by the team and given to the examiners at the presentation. New accounts for any role except admin can be created from "Create account" in the app.

### D. Screenshots

Screens of every role, taken from the live app during testing, are in `docs/phase3/explainer/shots/` (e-mail addresses of real users are blurred).
