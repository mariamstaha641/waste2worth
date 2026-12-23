# AI Models

Notebook: **[`waste2worth_models.ipynb`](waste2worth_models.ipynb)** (already executed, so all outputs and charts are visible on GitHub).

Dataset: Kaggle *AI-Powered Food Waste Management Dataset v1* – `data/food_waste_dataset.csv` (8,000 rows, 16 columns), described in `data/data_dictionary.csv`.

## Results on the synthetic Kaggle dataset (20% held-out test set)

| Model | Purpose | Best algorithm | Result | Target | Met |
|---|---|---|---|---|---|
| Waste-level classifier (Low/Medium/High) | FR 2 – identify high-waste-risk stock | XGBoost | **89.4% accuracy**, macro-F1 0.868, 5-fold CV 89.4% | ≥ 80% (Objective 2) | ✅ |
| Daily demand forecaster | FR 2 – forecast demand | XGBoost | **12.8% MAPE**, R² 0.837 | ≤ 20% error (Objective 4) | ✅ |

Compared algorithms: Logistic/Linear Regression, Decision Tree, Random Forest, XGBoost. Full tables are in `results/metrics.json`.

Explainability (NFR 6): permutation feature importance per model:
- Waste level is driven mostly by **remaining stock**, then shelf life and units sold.
- Demand is driven mostly by **business type**, then weather and promotion.

## Validation on real data – Genpact Food Demand dataset
Notebook: **[`waste2worth_genpact_real_data.ipynb`](waste2worth_genpact_real_data.ipynb)** – 456,548 real weekly records (145 weeks, 77 centres, 51 meals) from a meal-delivery company. Trained on weeks 1–135, tested on the **last 10 weeks** (time-based split, no look-ahead).

| Model | Item-level error (WAPE) | Planning-level error* | R² | Over-prepared (→ waste) | Shortage |
|---|---|---|---|---|---|
| Same as last week (common practice) | 34.8% | 22.6% | 0.76 | 18.1% | 16.7% |
| Moving average (4 weeks) | 35.9% | 24.0% | 0.66 | 20.1% | 15.8% |
| Linear Regression | 35.7% | 23.2% | 0.78 | 19.2% | 16.5% |
| Random Forest | 29.9% | 19.2% | 0.75 | 16.5% | 13.4% |
| **XGBoost** | **29.6%** | **19.2%** | **0.82** | **12.2%** | 17.4% |

\* planning level = one food category in one centre in one week (the level a kitchen plans purchasing at).

- **Objective 1 (reduce waste 20–30%) ✅** – preparing the XGBoost forecast instead of "same as last week" cuts over-preparation from 18.1% to 12.2% of demand → **32.6% less potential food waste**, with almost the same shortage level (+0.7 points).
- **Objective 4 (forecast error ≤ 20%) ✅** – 19.2% at planning level. Single meal × centre × week stays harder (29.6%) because weekly orders of one meal are very noisy.
- Strongest demand drivers: recent order history (weighted average, last week), **e-mail promotions**, price changes and homepage featuring → supports FR 4 (discounts / promotions move demand).

Charts: `results/genpact/`. Data: `data/genpact/` (train.csv, meal_info.csv, fulfilment_center_info.csv).

## Models running live in the app
`export_models_to_sql.py` turns the trained models into SQL functions (`database/07_ml_models.sql`), checked to give **exactly the same predictions as scikit-learn** on the whole test sets:
- waste-level classifier → Logistic Regression, 86.9% accuracy
- daily-demand forecaster → Decision Tree, 13.1% MAPE

`database/08_ml_integration.sql` uses them for the live waste risk per batch (`v_inventory_ai`), nightly forecasts (`refresh_forecasts`) and AI-aware discounts. Full explanation: `docs/phase3/results_real_data.md`.

## Leakage control
`Waste_Quantity`, `Waste_Reason` and `Donation_Made` describe the outcome, so they are never inputs. The forecaster only uses information known before the day starts (no `Units_Sold`).

## Files
- `results/`: charts for the report (EDA, model comparison, confusion matrix, predicted vs actual, feature importance) + `metrics.json`
- `models/`: trained pipelines (`joblib`), ready to load for predictions
- `reference/`: the original Kaggle notebook used as a starting point

Re-run: `pip install pandas scikit-learn xgboost seaborn jupyter` → `jupyter nbconvert --execute --inplace waste2worth_models.ipynb`
