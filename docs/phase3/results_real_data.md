# Results – Validation of the demand forecaster on real data

*(ready to paste into the Phase 3 report, Results chapter)*

## Why a second dataset?
The Kaggle *AI-Powered Food Waste Management* dataset used in Phase 2 is synthetic. It was enough to design and compare the models, but synthetic data cannot prove that the forecaster works on real customer behaviour. We therefore validated the demand forecaster on the **Genpact Food Demand Forecasting** dataset: real weekly orders from a meal-delivery company, released for the Genpact × Analytics Vidhya machine-learning hackathon. The Phase 2 dataset is still used for the waste-level classifier.

| Property | Value |
|---|---|
| Records | 456,548 weekly orders |
| Period | 145 weeks |
| Locations | 77 fulfilment centres (3 types, 8 regions) |
| Products | 51 meals in 14 categories and 4 cuisines |
| Inputs | checkout & base price, e-mail promotion, homepage featuring, centre and meal information |

## Method
- **Features:** order history of the previous 1–4 weeks, 2/4/8-week moving averages, an exponentially weighted average, the discount and the week-to-week price change, the price compared with other centres, promotion and featuring flags (this week and last week), week of year, and centre/meal attributes. Every history feature is shifted by one week, so the model never sees future data.
- **Time-based split:** we trained on weeks 1–135 and tested on the **last 10 weeks (136–145)**, which simulates real use.
- **Compared approaches:**
  - two business baselines: *same as last week* and a 4-week moving average
  - Linear Regression, Random Forest and XGBoost
- **Metrics:**
  - WAPE (total absolute error ÷ total demand), at item level and at planning level (centre × category × week)
  - R²
  - Over-preparation (forecast above real demand, which becomes potential waste) and shortage (forecast below real demand)

## Results (test weeks 136–145)

| Model | Item WAPE | Planning WAPE | R² | Over-prepared | Shortage |
|---|---|---|---|---|---|
| Same as last week | 34.8% | 22.6% | 0.76 | 18.1% | 16.7% |
| Moving average (4 weeks) | 35.9% | 24.0% | 0.66 | 20.1% | 15.8% |
| Linear Regression | 35.7% | 23.2% | 0.78 | 19.2% | 16.5% |
| Random Forest | 29.9% | 19.2% | 0.75 | 16.5% | 13.4% |
| **XGBoost** | **29.6%** | **19.2%** | **0.82** | **12.2%** | 17.4% |

## Item-level vs. planning-level error – why two numbers?
| | Item-level WAPE | Planning-level WAPE |
|---|---|---|
| What is forecast | **one meal** (e.g. chicken biryani) in **one centre** for **one week** | **one food category** (e.g. all rice bowls) in **one centre** for **one week** |
| Who uses it | menu-level fine tuning | the kitchen manager when ordering ingredients and planning preparation |
| XGBoost | 29.6% | **19.2%** |
| "Same as last week" | 34.8% | 22.6% |

WAPE = Σ|actual − forecast| ÷ Σ actual. At item level, every meal's weekly orders swing a lot because of promotions, price changes and random customer choice. Many of those swings cancel out when meals of the same category are added together, so the planning-level error is lower. Ingredients are bought per category (rice, chicken, vegetables), not per dish, so the planning level is the one that decides how much food is over-prepared. That is why Objective 4 is evaluated there. The item-level error is still reported for transparency, and the model beats every baseline at both levels.

## Discussion
- **Objective 4 (forecast error ≤ 20%) is met** at the level where kitchens plan purchasing: XGBoost reaches 19.2% WAPE per centre, food category and week, against 22.6% for the common "same as last week" practice. The error for a single meal in a single centre and week is higher (29.6%) because weekly orders for one meal are very noisy. XGBoost still beats every baseline at that level too.
- **Objective 1 (reduce food waste by 20–30%) is supported by the evidence.** If a kitchen prepares the XGBoost forecast instead of last week's quantity, over-preparation falls from 18.1% to 12.2% of demand. That is **32.6% less potential food waste**, while shortages stay almost the same (17.4% vs 16.7%).
- **Explainability (NFR 6):** the most important inputs are recent order history (the weighted average and last week's orders), **e-mail promotions**, price changes and homepage featuring. This confirms that promotions and discounts move demand, which supports the smart-discount feature (FR 4).
- **Limitations:**
  - **Weekly, not daily.** The real dataset records orders per week, while Waste2Worth forecasts per day. The real-data experiment proves that the *method* (features, XGBoost, time-based evaluation) works on real demand. The daily model inside the app is trained on the daily synthetic dataset and should be re-trained on the app's own daily records after a pilot of a few months.
  - The data comes from one delivery company, not from Egyptian restaurants or homes, so customer behaviour can differ (Ramadan, holidays, local dishes).
  - The waste estimate assumes that everything prepared above demand becomes waste, before discounts and donations recover part of it.

Notebook: `ml/waste2worth_genpact_real_data.ipynb` · Charts: `ml/results/genpact/`

## How the models run inside the app
Supabase cannot run Python, so `ml/export_models_to_sql.py` re-trains the models and translates them into SQL functions in `database/07_ml_models.sql`:

| SQL function | Model | Test result | Check |
|---|---|---|---|
| `ml_waste_level(...)` | Logistic Regression (3 classes, softmax) | 86.9% accuracy (target ≥ 80%) | identical to scikit-learn on all 1,600 test rows |
| `ml_daily_demand(...)` | Decision Tree (depth 8) | 13.1% MAPE (target ≤ 20%) | identical to scikit-learn on all 1,558 test rows (± 0.05 rounding) |

We chose these two models because they translate exactly into SQL and are easy to explain (NFR 6). XGBoost stays the best model offline (89.4% / 12.8%), but its hundreds of trees would make the database function too large.

`database/08_ml_integration.sql` connects the models to live app data:
- **`v_inventory_ai`** gives every batch in stock a live prediction. The forecaster predicts daily demand for the item, the expected sales until expiry are computed from it, and the classifier then predicts the waste level (Low / Medium / High) with probabilities. The app shows this as "AI waste risk" on each inventory card and as a KPI on the dashboard.
- **`refresh_forecasts(7)`** writes the next 7 days of forecasts for every branch and item into `demand_forecast`. It runs every night with `pg_cron`, and users can also trigger it from the Forecast screen.
- **`suggest_discounts()`** now also discounts batches the AI rates as *High* risk up to 7 days before expiry, not only items expiring within 4 days.
- **Safety:** a database trigger blocks donating any batch that has expired or that will expire before the pickup deadline.
