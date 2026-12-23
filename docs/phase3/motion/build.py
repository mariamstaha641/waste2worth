import re, json, base64, pathlib
R = pathlib.Path(__file__).parent; NM = R / 'node_modules'
h = (R / 'anim.html').read_text()
def b64(p): return base64.b64encode(pathlib.Path(p).read_bytes()).decode()
ff = ''.join(f"@font-face{{font-family:'Cairo';src:url(data:font/woff2;base64,{b64(NM/f'@fontsource/cairo/files/cairo-{s}-{w}-normal.woff2')}) format('woff2');font-weight:{w};unicode-range:{ur}}}"
             for w in (500, 700, 900) for s, ur in (('arabic', 'U+0600-06FF,U+0750-077F,U+FB50-FDFF,U+FE70-FEFF,U+200C-200F,U+060C'), ('latin', 'U+0000-00FF,U+2000-206F,U+2190-21FF,U+00B0')))
def icon(n):
    s = (NM / 'lucide-static/icons' / f'{n}.svg').read_text()
    s = re.sub(r'<!--.*?-->', '', s, flags=re.S).strip(); s = re.sub(r'\s+', ' ', s)
    return s.replace('width="24" height="24"', '').replace('class="lucide', 'class="i lucide')
h = re.sub(r'__ICON:([a-z0-9-]+)__', lambda m: icon(m.group(1)), h)
h = h.replace('/*FONTS*/', ff).replace('__LOGO__', 'data:image/png;base64,' + b64(R / 'logo_mark.png'))
h = h.replace('/*GSAP*/', (NM / 'gsap/dist/gsap.min.js').read_text())
h = h.replace('__ICONS__', json.dumps({'user': icon('user')}))
(R / 'motion.html').write_text(h); print('built', len(h))
