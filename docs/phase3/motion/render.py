import sys, json, subprocess, os
from playwright.sync_api import sync_playwright
DUR = json.load(open('durations.json')); FPS = 30
scenes = [int(x) for x in sys.argv[1].split(',')]
with sync_playwright() as p:
    b = p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--no-sandbox'])
    pg = b.new_page(viewport={'width': 1080, 'height': 1920})
    pg.add_init_script(f'window.DUR={json.dumps(DUR)}')
    pg.goto('file:///home/claude/motion/motion.html'); pg.wait_for_function('window.ready'); pg.wait_for_timeout(400)
    for i in scenes:
        n = round(DUR[i] * FPS); tmp = f'parts/s{i+1:02d}.tmp.mp4'
        ff = subprocess.Popen(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'image2pipe', '-framerate', str(FPS), '-c:v', 'mjpeg', '-i', '-',
                               '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '20', '-pix_fmt', 'yuv420p', '-r', str(FPS), tmp], stdin=subprocess.PIPE)
        for f in range(n):
            pg.evaluate(f'renderAt({i},{f / FPS})')
            ff.stdin.write(pg.screenshot(type='jpeg', quality=92))
        ff.stdin.close(); rc = ff.wait()
        if rc == 0: os.replace(tmp, f'parts/s{i+1:02d}.mp4')
        print('scene', i + 1, 'rc', rc, flush=True)
    b.close()
