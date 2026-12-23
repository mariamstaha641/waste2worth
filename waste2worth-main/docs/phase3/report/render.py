import json, subprocess, re, pathlib, sys
from playwright.sync_api import sync_playwright

ROOT = pathlib.Path(__file__).parent
HTML = ROOT / 'Waste2Worth_Phase3_Report.html'
PDF = ROOT / 'Waste2Worth_Phase3_Report.pdf'

def pdf():
    with sync_playwright() as p:
        b = p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--no-sandbox'])
        pg = b.new_page()
        pg.goto(HTML.as_uri())
        pg.wait_for_timeout(500)
        pg.pdf(path=str(PDF), prefer_css_page_size=True, print_background=True)
        b.close()

def norm(s):
    return re.sub(r'[^a-z0-9]', '', s.lower())

def find_pages():
    n = int(re.search(r'Pages:\s+(\d+)', subprocess.run(['pdfinfo', PDF], capture_output=True, text=True).stdout).group(1))
    texts = [norm(subprocess.run(['pdftotext', '-f', str(i), '-l', str(i), '-layout', PDF, '-'], capture_output=True, text=True).stdout) for i in range(1, n + 1)]
    entries = json.loads((ROOT / 'toc_entries.json').read_text())
    pages, start = {}, 4  # skip cover + front matter (search from page 4 onward, 1-based index)
    for kind, aid, label, name in entries:
        key = norm(name)[:28]
        for i in range(start - 1, n):
            if key in texts[i]:
                pages[aid] = i + 1; start = i + 1; break
    for k, needle in (('fig1', 'figure1systemarchitecture'), ('fig2', 'figure2loadtest')):
        for i in range(4, n):
            if needle in texts[i]:
                pages[k] = i + 1; break
    return pages, n

subprocess.run([sys.executable, ROOT / 'build.py'], check=True)
pdf()
pages, n = find_pages()
subprocess.run([sys.executable, ROOT / 'build.py', json.dumps(pages)], check=True)
pdf()
pages2, n2 = find_pages()
missing = [e[3] for e in json.loads((ROOT / 'toc_entries.json').read_text()) if e[1] not in pages2]
print('pages', n2, 'stable', pages == pages2, 'missing', missing)
