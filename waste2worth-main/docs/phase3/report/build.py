"""Build the designed Phase 3 report (HTML + PDF) from the Docs markdown export."""
import base64, re, json, sys, subprocess, pathlib, html
import markdown
from bs4 import BeautifulSoup

ROOT = pathlib.Path(__file__).parent
NM = ROOT / 'node_modules'
md_src = (ROOT / 'report.md').read_text()

# ---------- assets ----------
def b64(p):
    return base64.b64encode(pathlib.Path(p).read_bytes()).decode()

def font_face(family, path, weight):
    return f"@font-face{{font-family:'{family}';src:url(data:font/woff2;base64,{b64(path)}) format('woff2');font-weight:{weight};font-style:normal;font-display:block}}"

fonts = []
for w in (400, 500, 600, 700, 800):
    fonts.append(font_face('Jakarta', NM / f'@fontsource/plus-jakarta-sans/files/plus-jakarta-sans-latin-{w}-normal.woff2', w))
for w in (500, 600, 700, 800, 900):
    fonts.append(font_face('Epilogue', NM / f'@fontsource/epilogue/files/epilogue-latin-{w}-normal.woff2', w))
for w in (400, 700):
    fonts.append(font_face('Cairo', NM / f'@fontsource/cairo/files/cairo-arabic-{w}-normal.woff2', w))
fonts.append(font_face('Mono', NM / '@fontsource/jetbrains-mono/files/jetbrains-mono-latin-400-normal.woff2', 400))

def icon(name, cls='ic'):
    s = (NM / 'lucide-static/icons' / f'{name}.svg').read_text()
    s = re.sub(r'<!--.*?-->', '', s, flags=re.S).strip()
    s = re.sub(r'\s+', ' ', s)
    s = s.replace('width="24" height="24"', '').replace('class="lucide', f'class="{cls} lucide')
    return s

logo_mark = b64(ROOT / 'logo_mark.png')

# ---------- markdown → chapters ----------
body_md = md_src[md_src.index('## Abstract'):]
abbr_md = md_src[md_src.index('**List of Abbreviations**'):md_src.index('## Abstract')]
body_md = body_md.replace('&#91;', '[').replace('\\]', ']')
body_md = body_md.replace('| `database/` | SQL scripts 01–10: schema, security, views, seed data, workflows, recipes, AI models, AI integration, pickup safety, performance |',
                          '| `database/` | SQL scripts 01–20: schema, security, views, seed data, workflows, recipes, AI models and integration, pickup safety, performance, sign-up, data reset, onboarding, forecast fix, Arabic recipes |')
body_md = body_md.replace('[embedded content: system architecture · 3 clients, 1 backend]', '<div class="fig" data-fig="arch"></div>')
body_md = body_md.replace('[embedded content: load test on the live system · 12 Dec 2026 · testing/README.md]', '<div class="fig" data-fig="load"></div>')

chapters = re.split(r'(?m)^## ', body_md)[1:]
CH_ICON = {'Abstract': 'file-text', 'Introduction': 'target', 'System architecture': 'network', 'Database implementation': 'database',
           'Mobile application': 'smartphone', 'Admin web dashboard': 'layout-dashboard', 'AI models': 'brain-circuit',
           'Ask the Chef recipe assistant': 'chef-hat', 'User feedback survey': 'message-square-text',
           'Results against the objectives': 'trophy', 'Testing': 'flask-conical', 'Deployment': 'rocket',
           'Limitations and future work': 'compass', 'Conclusion': 'flag', 'Appendix': 'paperclip'}

def md_to_html(text):
    return markdown.markdown(text, extensions=['tables', 'fenced_code', 'sane_lists'])

CHIP = [
    (r'^Pass$', 'ok', 'Pass'), (r'^Met$', 'ok', None), (r'^Met \(feature\)$', 'ok', None), (r'^Met on demo data$', 'ok', None),
    (r'^Supported \(simulation\)$', 'info', None), (r'^To be measured in a pilot$', 'warn', None),
    (r'^Fail$', 'bad', None),
]

def slug(t):
    return re.sub(r'[^a-z0-9]+', '-', t.lower()).strip('-')

def enhance(fragment):
    soup = BeautifulSoup(fragment, 'html.parser')
    for table in soup.find_all('table'):
        wrap = soup.new_tag('div', attrs={'class': 'tcard'})
        table.wrap(wrap)
        heads = [th.get_text(strip=True) for th in table.find_all('th')]
        if heads and heads[0] == 'ID' and 'Actual' in heads:
            table['class'] = 'dense'
        if heads and heads[0] == 'Participant':
            table['class'] = 'fill'
        for td in table.find_all('td'):
            txt = td.get_text(strip=True)
            for pat, kind, label in CHIP:
                if re.match(pat, txt):
                    td.clear()
                    chip = soup.new_tag('span', attrs={'class': f'chip {kind}'})
                    chip.string = label or txt
                    td.append(chip)
                    break
            else:
                if re.match(r'^(FR|NFR|Obj\.|Chef)[\s\d,.–\-toandObjF]*$', txt) and len(txt) < 26:
                    td['class'] = 'req'
                m = re.match(r'^(TC-[A-Z0-9]+-\d+)( \(new\))?$', txt)
                if m:
                    td.clear()
                    c = soup.new_tag('code'); c.string = m.group(1); td.append(c)
                    if m.group(2):
                        n = soup.new_tag('span', attrs={'class': 'new'}); n.string = 'NEW'; td.append(n)
            if re.search(r'[؀-ۿ]', txt):
                td['class'] = (td.get('class') or []) + ['ar']
    for p in soup.find_all('p'):
        st = p.find('strong')
        if st and p.contents and p.contents[0] == st and st.get_text().startswith('How to read'):
            p['class'] = 'callout'
        elif st and p.contents and p.contents[0] == st and st.get_text().endswith('.'):
            p['class'] = 'lead-in'
    for h in soup.find_all('h3'):
        h['id'] = 's-' + slug(h.get_text())
    for a in soup.find_all('a'):
        a['target'] = '_blank'
    # bare URLs in cells → links
    for td in soup.find_all('td'):
        t = td.get_text(strip=True)
        if re.match(r'^https?://\S+$', t) and not td.find('a'):
            td.clear(); a = soup.new_tag('a', href=t, target='_blank'); a.string = t.replace('https://', ''); td.append(a)
    for code in soup.find_all('code'):
        if code.parent.name != 'pre' and len(code.get_text()) > 34:
            code['class'] = 'long'
    return str(soup)

# ---------- figures ----------
def arch_svg():
    g = '#156A5C'; g2 = '#1F8A76'; ink = '#0E2B24'; mute = '#5B6B66'; line = '#BFE3D6'
    def box(x, y, w, h, title, sub, ic, fill='#FFFFFF', stroke=line, tcol=ink):
        return (f'<rect x="{x}" y="{y}" width="{w}" height="{h}" rx="14" fill="{fill}" stroke="{stroke}" stroke-width="1.5"/>'
                f'<g transform="translate({x+14},{y+13})" color="{g}">{icon(ic, "si").replace("<svg ", "<svg width=\"22\" height=\"22\" ",1)}</g>'
                f'<text x="{x+46}" y="{y+28}" font-family="Epilogue" font-weight="700" font-size="14" fill="{tcol}">{title}</text>'
                + ''.join(f'<text x="{x+14}" y="{y+52+i*16}" font-family="Jakarta" font-size="11.5" fill="{mute}">{s}</text>' for i, s in enumerate(sub)))
    s = [f'<svg viewBox="0 0 760 430" xmlns="http://www.w3.org/2000/svg" class="arch" role="img" aria-label="System architecture">',
         '<defs><linearGradient id="bg" x1="0" x2="1"><stop offset="0" stop-color="#156A5C"/><stop offset="1" stop-color="#1F8A76"/></linearGradient>',
         f'<marker id="ar" viewBox="0 0 10 10" refX="9" refY="5" markerWidth="7" markerHeight="7" orient="auto"><path d="M0,0 L10,5 L0,10 z" fill="{g}"/></marker></defs>']
    # clients
    s.append(f'<text x="20" y="22" font-family="Jakarta" font-weight="700" font-size="11" letter-spacing="1.5" fill="{g}">CLIENTS</text>')
    s.append(box(20, 34, 230, 92, 'Mobile app', ['Flutter · Android APK', 'Provider · Charity · Driver'], 'smartphone'))
    s.append(box(265, 34, 230, 92, 'Web app', ['Same Flutter code, web build', 'GitHub Pages /app/'], 'layout-dashboard'))
    s.append(box(510, 34, 230, 92, 'Admin dashboard', ['HTML · JS · Chart.js', 'GitHub Pages /admin/'], 'layout-dashboard'))
    for x in (135, 380, 625):
        s.append(f'<line x1="{x}" y1="128" x2="{x}" y2="168" stroke="{g}" stroke-width="2" marker-end="url(#ar)"/>')
    s.append(f'<text x="392" y="154" font-family="Jakarta" font-size="11" fill="{mute}">HTTPS · Supabase API · login session</text>')
    # backend band
    s.append(f'<rect x="20" y="172" width="720" height="176" rx="18" fill="url(#bg)"/>')
    s.append(f'<text x="40" y="198" font-family="Jakarta" font-weight="700" font-size="11" letter-spacing="1.5" fill="#CFF3E8">SUPABASE BACKEND · ONE SOURCE OF TRUTH</text>')
    inner = [('Auth', ['E-mail confirmation', 'Password reset · roles'], 'user-round'),
             ('PostgreSQL', ['25+ tables · RLS', 'Triggers · business rules'], 'database'),
             ('AI in SQL', ['Waste-risk classifier', '7-day demand forecast'], 'brain-circuit'),
             ('Jobs', ['pg_cron 03:00 nightly', 'forecast refresh'], 'calendar')]
    for i, (t, sub, ic) in enumerate(inner):
        x = 40 + i * 174
        s.append(box(x, 212, 160, 116, t, sub, ic, fill='#FFFFFF', stroke='#FFFFFF'))
    # side: python + gmail
    s.append(f'<line x1="135" y1="388" x2="135" y2="352" stroke="{g}" stroke-width="2" stroke-dasharray="5 4" marker-end="url(#ar)"/>')
    s.append(box(20, 360, 340, 62, 'Offline training', ['Python notebooks → export_models_to_sql.py → SQL'], 'flask-conical', fill='#F4FFF9'))
    s.append(f'<line x1="560" y1="352" x2="560" y2="388" stroke="{g}" stroke-width="2" stroke-dasharray="5 4" marker-end="url(#ar)"/>')
    s.append(box(400, 360, 340, 62, 'Gmail SMTP', ['Sign-up confirmation and reset e-mails (AR / EN)'], 'message-square-text', fill='#F4FFF9'))
    s.append('</svg>')
    return ''.join(s)

def load_svg():
    data = [(1, 100, 278, 278), (10, 100, 371, 586), (25, 100, 697, 1291), (50, 98.7, 1363, 2530), (100, 68, 2339, 4291)]
    W, H, L, B, T = 720, 320, 60, 270, 56
    bw = 86; gap = (W - L - 20 - bw * 5) / 4
    y = lambda v: B - (v / 100) * (B - T)
    s = [f'<svg viewBox="0 0 {W} {H+30}" xmlns="http://www.w3.org/2000/svg" class="chart" role="img" aria-label="Load test">']
    for v in (0, 25, 50, 75, 100):
        s.append(f'<line x1="{L}" x2="{W-20}" y1="{y(v)}" y2="{y(v)}" stroke="#E3EFEA"/>'
                 f'<text x="{L-10}" y="{y(v)+4}" text-anchor="end" font-family="Jakarta" font-size="11" fill="#6B7A75">{v}%</text>')
    for i, (n, pct, med, p95) in enumerate(data):
        x = L + 10 + i * (bw + gap)
        ok = pct >= 95
        col = '#1F8A76' if ok else '#D9822B'
        s.append(f'<rect x="{x}" y="{y(pct)}" width="{bw}" height="{B-y(pct)}" rx="8" fill="{col}"/>')
        s.append(f'<text x="{x+bw/2}" y="{y(pct)-8}" text-anchor="middle" font-family="Epilogue" font-weight="800" font-size="15" fill="{col}">{pct:g}%</text>')
        s.append(f'<text x="{x+bw/2}" y="{B+20}" text-anchor="middle" font-family="Jakarta" font-weight="700" font-size="12" fill="#0E2B24">{n} at once</text>')
        s.append(f'<text x="{x+bw/2}" y="{B+36}" text-anchor="middle" font-family="Jakarta" font-size="10.5" fill="#6B7A75">p95 {p95:,} ms</text>')
    s.append(f'<line x1="{L}" x2="{W-20}" y1="{y(95)}" y2="{y(95)}" stroke="#BA1A1A" stroke-width="1.6" stroke-dasharray="6 4"/>'
             f'<text x="{W-22}" y="{y(95)-6}" text-anchor="end" font-family="Jakarta" font-weight="700" font-size="11" fill="#BA1A1A">target 95% within 3 s</text>')
    s.append(f'<text x="{L}" y="16" font-family="Jakarta" font-weight="700" font-size="11" letter-spacing="1.2" fill="#156A5C">SHARE OF REQUESTS ANSWERED WITHIN 3 SECONDS</text>')
    s.append('</svg>')
    return ''.join(s)

FIGS = {'arch': (arch_svg, 'Figure 1 – System architecture: three clients, one Supabase backend with the AI models inside the database.'),
        'load': (load_svg, 'Figure 2 – Load test on the live system, 12 Dec 2026. Met up to 50 simultaneous requests; not met at 100 (free tier).')}

def figures(h):
    def rep(m):
        f, cap = FIGS[m.group(1)]
        return f'<figure class="figure">{f()}<figcaption>{cap}</figcaption></figure>'
    h = re.sub(r'<p>\s*<div class="fig" data-fig="(\w+)"></div>\s*</p>', rep, h)
    return re.sub(r'<div class="fig" data-fig="(\w+)"></div>', rep, h)

# ---------- KPI blocks ----------
def kpis(items):
    out = ['<div class="kpis">']
    for ic, val, lab, sub, kind in items:
        out.append(f'<div class="kpi {kind}"><div class="kic">{icon(ic)}</div><div class="kv">{val}</div><div class="kl">{lab}</div><div class="ks">{sub}</div></div>')
    out.append('</div>')
    return ''.join(out)

ABSTRACT_KPIS = kpis([
    ('recycle', '32.6%', 'less over-preparation', 'real Genpact orders · target −20%', 'ok'),
    ('target', '19.2%', 'forecast error (WAPE)', 'planning level · target ≤ 20%', 'ok'),
    ('brain-circuit', '89.4%', 'waste-risk accuracy', 'held-out test set · target ≥ 80%', 'ok'),
    ('circle-check', '41 / 41', 'automated tests pass', 'live database · 12 Dec 2026', 'ok'),
    ('users', '80', 'survey responses', 'shaped the design', 'info'),
    ('triangle-alert', '68%', 'within 3 s at 100 users', 'free tier · target 95%', 'warn'),
])
TEST_KPIS = kpis([
    ('flask-conical', '41 / 41', 'SQL test cases', 'FR 1–7 · NFR 1–3 · new features', 'ok'),
    ('smartphone', '12 / 12', 'Flutter unit tests', 'run on every push', 'ok'),
    ('book-open-check', '12', 'defects fixed', '3 by tests · 9 by the team', 'info'),
    ('triangle-alert', '68%', 'NFR 1 at 100 requests', 'not met on free tier', 'warn'),
])

# ---------- chapters ----------
chap_html = []
toc_entries = []
num = 0
for ch in chapters:
    title, _, rest = ch.partition('\n')
    title = title.strip()
    m = re.match(r'Chapter (\d+): (.*)', title)
    if m:
        num_s, name = m.group(1), m.group(2)
        label = f'Chapter {int(num_s):02d}'
    else:
        num_s, name, label = '', title, ('Appendix' if title == 'Appendix' else 'Summary')
    rest = rest.strip()
    # lead paragraph = first paragraph if it is plain text
    lead = ''
    first, _, after = rest.partition('\n\n')
    if not first.startswith(('|', '#', '-', '1.', '<', '`')):
        lead, rest = first, after
    h = figures(enhance(md_to_html(rest)))
    if title == 'Abstract':
        h = ABSTRACT_KPIS + h
    if title == 'Chapter 10: Testing':
        h = TEST_KPIS + h
    cid = 'c-' + slug(title)
    toc_entries.append(('ch', cid, label, name))
    for h3 in re.findall(r'<h3 id="([^"]+)">(.*?)</h3>', h):
        toc_entries.append(('sec', h3[0], '', BeautifulSoup(h3[1], 'html.parser').get_text()))
    lead_html = f'<p class="lead">{md_to_html(lead)[3:-4]}</p>' if lead else ''
    chap_html.append(f'''<section class="chapter" id="{cid}">
  <header class="ch-band">
    <div class="ch-ic">{icon(CH_ICON.get(name, 'leaf'))}</div>
    <div class="ch-txt"><div class="ch-label">{label}</div><h2>{html.escape(name)}</h2></div>
    <div class="ch-num">{num_s}</div>
  </header>
  {lead_html}
  {h}
</section>''')

# ---------- cover ----------
team = [('Bsmala Mohamed Abdulhamid', '241009208'), ('Shrook Alaa Fakhri', '241009250'), ('Mariam Salah Eldeen', '241008727'),
        ('Omnia Safwat Mohamed Shrif', '242008502'), ('Shimaa Ahmed Mohamed Mahmoud', '241008863'), ('Hassan Mahmoud Hassan', '231008940'),
        ('Alhussien Mahmoud Hussien', '241009243'), ('Ahmed Esmat', '14101153')]
team_html = ''.join(f'<div class="tm"><span class="av">{n.split()[0][0]}{n.split()[-1][0]}</span><span class="tn">{n}</span><span class="ti">{i}</span></div>' for n, i in team)

cover = f'''<section class="cover">
  <div class="cv-blob a"></div><div class="cv-blob b"></div>
  <div class="cv-top">
    <div class="uni">{icon('graduation-cap')}<div><b>Arab Academy for Science, Technology &amp; Maritime Transport</b><span>College of Computing and Information Technology</span></div></div>
  </div>
  <div class="cv-hero">
    <img class="logo" src="data:image/png;base64,{logo_mark}" alt="Waste2Worth logo"/>
    <div class="brand">Waste<span>2</span>Worth</div>
    <div class="tag">Turn food waste into worth</div>
    <h1>Software Requirements Specification<br/><span>Food Waste Reduction System</span></h1>
    <div class="phase">{icon('sparkles')} Phase 3 Report · Implementation and Testing</div>
  </div>
  <div class="cv-stats">
    <div class="st"><b>32.6%</b><span>less over-preparation on real orders</span></div>
    <div class="st"><b>41 / 41</b><span>automated tests pass on the live system</span></div>
    <div class="st"><b>3 + 1</b><span>roles in one app, plus an admin dashboard</span></div>
    <div class="st"><b>2</b><span>AI models running inside the database</span></div>
  </div>
  <div class="cv-meta">
    <div class="meta"><span>Course</span><b>SRS – Software Requirements Specification</b></div>
    <div class="meta"><span>Presented to</span><b>Dr. Tamer Abdellatif</b></div>
    <div class="meta"><span>Submission</span><b>Sunday, 13 December 2026</b></div>
  </div>
  <div class="cv-team">
    <div class="cv-h">{icon('users')} Presented by</div>
    <div class="tgrid">{team_html}</div>
  </div>
</section>'''

# ---------- abbreviations ----------
abbr_rows = re.findall(r'^\| ([^|]+) \| ([^|]+) \|$', abbr_md, flags=re.M)[2:]
abbr_html = '<div class="abbr">' + ''.join(f'<div class="ab"><b>{html.escape(a.strip())}</b><span>{html.escape(b.strip())}</span></div>' for a, b in abbr_rows) + '</div>'

def build(pages):
    toc_items = []
    for kind, aid, label, name in toc_entries:
        pg = pages.get(aid, '')
        if kind == 'ch':
            toc_items.append(f'<a class="t-ch" href="#{aid}"><span class="t-lab">{label}</span><span class="t-name">{html.escape(name)}</span><span class="t-dots"></span><span class="t-pg">{pg}</span></a>')
        else:
            toc_items.append(f'<a class="t-sec" href="#{aid}"><span class="t-name">{html.escape(name)}</span><span class="t-dots"></span><span class="t-pg">{pg}</span></a>')
    front = f'''<section class="front" id="toc">
  <header class="fr-h"><div class="fr-ic">{icon('list-tree')}</div><h2>Table of Contents</h2></header>
  <nav class="toc">{''.join(toc_items)}</nav>
</section>
<section class="front" id="abbr">
  <header class="fr-h"><div class="fr-ic">{icon('book-open-check')}</div><h2>List of Abbreviations</h2></header>
  {abbr_html}
  <header class="fr-h small"><div class="fr-ic">{icon('list-tree')}</div><h2>List of Figures</h2></header>
  <nav class="toc figs">
    <a class="t-sec" href="#c-chapter-2-system-architecture"><span class="t-name">Figure 1 – System architecture</span><span class="t-dots"></span><span class="t-pg">{pages.get('fig1','')}</span></a>
    <a class="t-sec" href="#s-10-4-load-test-nfr-1"><span class="t-name">Figure 2 – Load test on the live system</span><span class="t-dots"></span><span class="t-pg">{pages.get('fig2','')}</span></a>
  </nav>
</section>'''
    css = (ROOT / 'style.css').read_text()
    return f'''<!DOCTYPE html>
<html lang="en"><head><meta charset="utf-8"/><meta name="viewport" content="width=device-width,initial-scale=1"/>
<title>Waste2Worth – Phase 3 Report</title>
<meta name="claude:search" content="A formal university project report for a food waste reduction system, designed in the style of its mobile app with green gradient chapter banners, KPI cards and styled tables. It covers implementation, AI models, testing results and limitations, with a cover page, table of contents and list of abbreviations. Printable as an A4 PDF."/>
<style>:root{{color-scheme:light}}</style>
<style>{''.join(fonts)}{css}</style></head>
<body>
{cover}
{front}
<main>{''.join(chap_html)}</main>
</body></html>'''

if __name__ == '__main__':
    pages = json.loads(sys.argv[1]) if len(sys.argv) > 1 else {}
    (ROOT / 'Waste2Worth_Phase3_Report.html').write_text(build(pages))
    (ROOT / 'toc_entries.json').write_text(json.dumps(toc_entries))
    print('ok', len(toc_entries))
