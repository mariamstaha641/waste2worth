/// Supabase project (publishable key is safe to ship in the client; data is protected by RLS).
const supabaseUrl = 'https://uhsdhkudjhllpaybyaoj.supabase.co';
const supabaseKey = 'sb_publishable_uUX4-4aKx1ciqLKYifyoEA_CTxnRMbP';

/// Where links in emails (confirm account, reset password) open. Must be in Supabase → Auth → URL configuration.
const appUrl = 'https://2nsary.github.io/waste2worth/app/';

/// AI model results on the held-out test set (see ml/results/metrics.json)
const classifierAccuracy = 0.894;
const forecastMape = 12.8;

/// Models running inside the database (database/07_ml_models.sql, exported by ml/export_models_to_sql.py)
const deployedClassifierAccuracy = 0.869; // Logistic Regression
const deployedForecastMape = 13.1; // Decision Tree

/// Demand forecaster validated on real Genpact data (ml/results/genpact/metrics.json)
const realDataWasteAvoided = 32.6;
