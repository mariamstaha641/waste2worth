import json, re, math
R=json.load(open('/tmp/rec/all.json'))
halal=re.compile(r'\b(pork|bacon|ham|hams|prosciutto|pancetta|lard|pepperoni|salami|chorizo|guanciale|wine|beer|ale|lager|rum|brandy|cognac|bourbon|vodka|whiskey|whisky|sherry|liqueur|tequila|champagne|gin|kahlua|amaretto|marsala|sake|mirin|schnapps|vermouth|baileys|grand marnier|triple sec|creme de)\b',re.I)
pantry=re.compile(r'^(.* )?(salt|pepper|salt and pepper|water|oil|cooking spray|ice|ice cubes|sugar|flour|butter|margarine|baking soda|baking powder|vanilla|vanilla extract|garlic powder|onion powder|dried oregano|dried basil|dried thyme|paprika|ground cinnamon|cinnamon)$',re.I)
notp=re.compile(r'(bell|jalapeno|chili|chile|cayenne|red pepper|green pepper|ice cream)',re.I)
def isp(i): return bool(pantry.match(i)) and not notp.search(i)
R=[r for r in R if not any(halal.search(x) for x in r['ingredients']+[r['name']])]
def rank(have, tag=None, maxmin=None):
    out=[]
    for r in R:
        if tag and tag not in r['tags']: continue
        if maxmin and r['minutes']>maxmin: continue
        matched=set(); cover=set()
        for ing in r['ingredients']:
            for h in have:
                if re.search(r'\b'+re.escape(h)+r'(s|es)?\b',ing,re.I): matched.add(ing); cover.add(h)
        if not matched: continue
        missing=[i for i in r['ingredients'] if i not in matched and not isp(i)]
        denom=max(1,len([i for i in r['ingredients'] if not isp(i) or i in matched]))
        n=len(r['ingredients'])
        score=len(cover)*3+0.03*(100*len(matched)/max(1,n))-len(missing)+0.4*(r['rating_avg'] or 0)+0.3*math.log(1+(r['rating_count'] or 0))
        out.append((score,r['rating_count'] or 0,r['recipe_id']))
    out.sort(reverse=True)
    return [x[2] for x in out]
kw=['bread','croissant','cake','milk','cheese','yogurt','banana','orange','strawberry','chicken','ground beef','fish','tomato','lettuce','potato','rice','lentil',
    'egg','onion','carrot','cucumber','lemon','apple','pasta','chickpeas','eggplant','zucchini','bell pepper','spinach','mushroom','tuna','honey','dates','oats','chocolate','cream','beef','shrimp','mango','corn']
combos=[['egg','tomato','cheese'],['chicken','rice'],['potato','onion'],['egg','potato'],['chicken','potato'],['tomato','onion','garlic'],['milk','egg'],['banana','milk'],['bread','cheese'],['ground beef','potato'],['ground beef','pasta'],['fish','lemon'],['chicken','tomato']]
sel=[]
def add(ids,k):
    for i in ids[:k]:
        if i not in sel: sel.append(i)
for k in kw: add(rank([k]),3)
for c in combos: add(rank(c),2)
for tag in ['breakfast','main-dish','desserts','vegetarian']:
    for k in ['egg','chicken','tomato','potato','milk','banana','cheese','strawberry','rice','bread']:
        add(rank([k],tag=tag),1)
for k in ['egg','chicken','tomato','potato','cheese','banana']:
    add(rank([k],maxmin=30),1)
print(len(sel))
by={r['recipe_id']:r for r in R}
words=sum(len(' '.join([by[i]['name']]+by[i]['ingredients']+by[i]['steps']).split()) for i in sel)
print('words',words)
json.dump([by[i] for i in sel],open('/tmp/rec/sel.json','w'),ensure_ascii=False)
