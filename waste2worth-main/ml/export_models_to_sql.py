"""Deploy the trained models INSIDE the database (Supabase / PostgreSQL) so the app gets live AI predictions.

Supabase cannot run Python/scikit-learn, so we translate two trained scikit-learn pipelines into SQL functions:
  * ml_waste_level(...)   – Logistic Regression waste-level classifier (Low / Medium / High + probabilities)
  * ml_daily_demand(...)  – Decision Tree daily-demand forecaster
Both are re-trained exactly like in waste2worth_models.ipynb (same features, same 80/20 split, same seed),
then the SQL functions are checked against scikit-learn on the whole test set (they must agree 100%).
Run:  python export_models_to_sql.py   ->  database/07_ml_models.sql
"""
import json
from pathlib import Path

import numpy as np
import pandas as pd
from sklearn.compose import ColumnTransformer
from sklearn.impute import SimpleImputer
from sklearn.linear_model import LogisticRegression
from sklearn.metrics import accuracy_score, mean_absolute_percentage_error
from sklearn.model_selection import train_test_split
from sklearn.pipeline import Pipeline
from sklearn.preprocessing import LabelEncoder, OneHotEncoder, StandardScaler
from sklearn.tree import DecisionTreeRegressor

ROOT = Path(__file__).parent
SEED = 42
df = pd.read_csv(ROOT / 'data/food_waste_dataset.csv')
d = pd.to_datetime(df.Date)
df['Month'] = d.dt.month
df['DayOfWeek'] = d.dt.dayofweek
CAT = ['Business_Type', 'Food_Category', 'Promotion', 'Weather', 'Month', 'DayOfWeek']


def prep(num):
    return ColumnTransformer([
        ('num', Pipeline([('imp', SimpleImputer(strategy='median')), ('sc', StandardScaler())]), num),
        ('cat', Pipeline([('imp', SimpleImputer(strategy='most_frequent')),
                          ('oh', OneHotEncoder(handle_unknown='ignore', sparse_output=False))]), CAT)])


# ---------------- Model 1: waste-level classifier ----------------
NUM1 = ['Purchase_Quantity', 'Units_Sold', 'Remaining_Stock', 'Shelf_Life_Days', 'Storage_Temperature', 'Daily_Demand']
X1 = df[NUM1 + CAT]
le = LabelEncoder().fit(['Low', 'Medium', 'High'])
y1 = le.transform(df.Waste_Level)
Xtr, Xte, ytr, yte = train_test_split(X1, y1, test_size=0.2, stratify=y1, random_state=SEED)
clf = Pipeline([('prep', prep(NUM1)), ('model', LogisticRegression(max_iter=3000, class_weight='balanced'))]).fit(Xtr, ytr)
acc = accuracy_score(yte, clf.predict(Xte))
print(f'classifier (logistic regression) accuracy {acc:.3f}')

# ---------------- Model 2: daily-demand forecaster ----------------
NUM2 = ['Purchase_Quantity', 'Shelf_Life_Days', 'Storage_Temperature']
dd = df[df.Daily_Demand.notna()]
X2 = dd[NUM2 + CAT]
y2 = dd.Daily_Demand
X2tr, X2te, y2tr, y2te = train_test_split(X2, y2, test_size=0.2, random_state=SEED)
reg = Pipeline([('prep', prep(NUM2)), ('model', DecisionTreeRegressor(max_depth=8, random_state=SEED))]).fit(X2tr, y2tr)
mape = mean_absolute_percentage_error(y2te, reg.predict(X2te)) * 100
print(f'forecaster (decision tree) MAPE {mape:.2f}%')

# ---------------- SQL generation helpers ----------------
PARAMS = {  # dataset column -> SQL parameter
    'Business_Type': 'p_business', 'Food_Category': 'p_category', 'Promotion': 'p_promotion', 'Weather': 'p_weather',
    'Month': 'p_month', 'DayOfWeek': 'p_dow', 'Purchase_Quantity': 'p_purchase', 'Units_Sold': 'p_sold',
    'Remaining_Stock': 'p_remaining', 'Shelf_Life_Days': 'p_shelf_life', 'Storage_Temperature': 'p_temp',
    'Daily_Demand': 'p_demand',
}


def lit(v):
    return str(int(v)) if isinstance(v, (int, np.integer)) else "'" + str(v).replace("'", "''") + "'"


def feature_exprs(pipe, num):
    """SQL expression for every transformed feature (same order as the scikit-learn output)."""
    ct = pipe.named_steps['prep']
    npipe, cpipe = ct.named_transformers_['num'], ct.named_transformers_['cat']
    med, mean, scale = npipe.named_steps['imp'].statistics_, npipe.named_steps['sc'].mean_, npipe.named_steps['sc'].scale_
    exprs, raw = [], []
    for c, m, mu, s in zip(num, med, mean, scale):
        p = PARAMS[c]
        exprs.append(f'((coalesce({p}, {float(m)!r}) - {float(mu)!r}) / {float(s)!r})')
        raw.append(('num', c, float(m), float(mu), float(s)))
    most = cpipe.named_steps['imp'].statistics_
    for c, mf, cats in zip(CAT, most, cpipe.named_steps['oh'].categories_):
        p = PARAMS[c]
        for v in cats:
            exprs.append(f'(case when coalesce({p}, {lit(mf)}) = {lit(v)} then 1 else 0 end)')
            raw.append(('cat', c, v, mf))
    return exprs, raw


# Logistic regression -> softmax in SQL
e1, _ = feature_exprs(clf, NUM1)
lr = clf.named_steps['model']
logits = []
for k in range(len(le.classes_)):
    terms = [f'{float(lr.intercept_[k])!r}'] + [f'{float(w)!r} * {e}' for w, e in zip(lr.coef_[k], e1) if abs(w) > 1e-12]
    logits.append(' + '.join(terms))

# Decision tree -> nested CASE in SQL (thresholds converted back to raw units)
_, raw2 = feature_exprs(reg, NUM2)
t = reg.named_steps['model'].tree_


def node(i, depth=1):
    if t.children_left[i] == -1:
        return f'{float(t.value[i][0][0])!r}'
    f, thr = raw2[t.feature[i]], t.threshold[i]
    left, right = node(t.children_left[i], depth + 1), node(t.children_right[i], depth + 1)
    pad = '  ' * depth
    if f[0] == 'num':
        _, c, med, mu, s = f
        cond = f'coalesce({PARAMS[c]}, {float(med)!r}) <= {float(thr * s + mu)!r}'
    else:  # one-hot: value <= 0.5 means "not this category"
        _, c, v, mf = f
        cond = f'coalesce({PARAMS[c]}, {lit(mf)}) <> {lit(v)}'
    return f'(case when {cond}\n{pad}then {left}\n{pad}else {right} end)'


tree_sql = node(0)

sql = f"""-- =====================================================================
-- 07_ml_models.sql : AI models deployed inside the database (generated by ml/export_models_to_sql.py)
--   ml_waste_level  : Logistic Regression waste-level classifier – test accuracy {acc:.1%}
--   ml_daily_demand : Decision Tree daily-demand forecaster      – test MAPE {mape:.1f}%
-- Training data: Kaggle AI-Powered Food Waste Management dataset (8,000 rows), same split as the notebook.
-- =====================================================================

create or replace function public.ml_waste_level(
  p_business text, p_category text, p_purchase numeric, p_sold numeric, p_remaining numeric,
  p_shelf_life numeric, p_temp numeric, p_demand numeric, p_promotion text, p_weather text, p_month int, p_dow int)
returns table (level text, p_low numeric, p_medium numeric, p_high numeric)
language sql immutable as $$
  with z as (
    select {logits[0]} as z_high,
           {logits[1]} as z_low,
           {logits[2]} as z_medium
  ), e as (
    select exp(z_high - greatest(z_high, z_low, z_medium)) as eh,
           exp(z_low - greatest(z_high, z_low, z_medium)) as el,
           exp(z_medium - greatest(z_high, z_low, z_medium)) as em
    from z
  )
  select case when el >= em and el >= eh then 'Low' when em >= eh then 'Medium' else 'High' end,
         round((el / (el + em + eh))::numeric, 3), round((em / (el + em + eh))::numeric, 3), round((eh / (el + em + eh))::numeric, 3)
  from e;
$$;

create or replace function public.ml_daily_demand(
  p_business text, p_category text, p_purchase numeric, p_shelf_life numeric, p_temp numeric,
  p_promotion text, p_weather text, p_month int, p_dow int)
returns numeric language sql immutable as $$
  select round(({tree_sql})::numeric, 1);
$$;
"""
out = ROOT.parent / 'database/07_ml_models.sql'
out.write_text(sql, encoding='utf-8')
print('wrote', out, f'{len(sql) / 1024:.0f} KB')
assert list(le.classes_) == ['High', 'Low', 'Medium']

# test cases for the SQL check (whole test sets)
Xte.assign(y=le.inverse_transform(clf.predict(Xte))).to_csv('/tmp/clf_check.csv', index=False)
X2te.assign(y=reg.predict(X2te)).to_csv('/tmp/reg_check.csv', index=False)
json.dump({'classifier_accuracy': acc, 'forecaster_mape': mape}, open(ROOT / 'results/in_database_models.json', 'w'), indent=2)
