"""Build SQL insert files for the recipe knowledge base of the "Ask the Chef" chatbot.

Input : recipes_clean_50k.parquet (Hugging Face dataset tamako1912sjtu/retrieval-cook-50k)
Output: database/recipes/load_01.sql, load_02.sql, ... (run after 06_recipes.sql)

We keep the most popular, practical recipes (≤ 14 ingredients, ≤ 3 hours, with steps)
so the free Supabase database stays small and search stays fast.
Usage: python build_recipe_sql.py recipes_clean_50k.parquet [N]
"""
import json
import math
import sys
from pathlib import Path

import numpy as np
import pandas as pd

SRC = sys.argv[1]
N = int(sys.argv[2]) if len(sys.argv) > 2 else 12000
OUT = Path(__file__).parent
CHUNK = 200


def as_list(v):
    if v is None or (isinstance(v, float) and math.isnan(v)):
        return []
    if isinstance(v, (list, tuple, np.ndarray)):
        return [str(x).strip() for x in v if str(x).strip()]
    s = str(v).strip()
    if s.startswith('['):
        try:
            return [str(x).strip() for x in json.loads(s.replace("'", '"')) if str(x).strip()]
        except Exception:
            pass
    return [x.strip() for x in s.split('|') if x.strip()] if '|' in s else [s]


def q(s):
    return "'" + str(s).replace("'", "''") + "'"


def arr(xs):
    return 'ARRAY[' + ','.join(q(x[:300]) for x in xs) + ']::text[]' if xs else "'{}'::text[]"


def num(v, default='null'):
    try:
        f = float(v)
        return default if math.isnan(f) else repr(round(f, 4))
    except Exception:
        return default


df = pd.read_parquet(SRC)
print('loaded', df.shape, list(df.columns))
df['ing'] = df['ingredients_normalized'].map(as_list)
df['stp'] = df['steps'].map(as_list)
df['tg'] = df['tags'].map(as_list)
df = df[(df.ing.str.len().between(2, 14)) & (df.stp.str.len() >= 1) & (df.minutes.between(1, 180))]
df = df.sort_values(['popularity_score', 'rating_count'], ascending=False).head(N)
print('kept', len(df))

for f in OUT.glob('load_*.sql'):
    f.unlink()
rows = []
for _, r in df.iterrows():
    tags = [t for t in r.tg if t in {'vegetarian', 'vegan', 'breakfast', 'desserts', 'main-dish', 'side-dishes', 'easy',
                                     '15-minutes-or-less', '30-minutes-or-less', 'healthy', 'low-fat', 'beginner-cook', 'kid-friendly'}]
    rows.append('(' + ','.join([
        str(int(r.recipe_id)), q(str(r['name']).strip()[:200]), q(str(r.get('description') or '')[:600]),
        str(int(r.minutes)), arr([i.lower() for i in r.ing]), arr(r.stp[:25]), arr(tags), str(len(r.ing)),
        num(r.get('rating_avg')), str(int(r.get('rating_count') or 0)), num(r.get('popularity_score')),
    ]) + ')')

for k in range(0, len(rows), CHUNK):
    part = rows[k:k + CHUNK]
    sql = ('insert into recipe (recipe_id, name, description, minutes, ingredients, steps, tags, n_ingredients, '
           'rating_avg, rating_count, popularity_score) values\n' + ',\n'.join(part) +
           '\non conflict (recipe_id) do nothing;\n')
    (OUT / f'load_{k // CHUNK + 1:02d}.sql').write_text(sql, encoding='utf-8')
print('files', len(list(OUT.glob('load_*.sql'))))
