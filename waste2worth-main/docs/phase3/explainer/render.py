"""Render scenes of the explainer.  usage: render.py snap SCENE T [SCENE T ...]  |  render.py scenes 0 1 2 ..."""
import asyncio, subprocess, sys, os, json
from playwright.async_api import async_playwright

FPS = 30
DUR = [16.77, 14.84, 17.40, 20.77, 18.83, 21.16, 17.40, 17.24, 19.07, 18.99, 9.25]
HERE = os.path.dirname(os.path.abspath(__file__))


async def page(p):
    b = await p.chromium.launch(executable_path='/usr/bin/google-chrome', args=['--allow-file-access-from-files'])
    pg = await b.new_page(viewport={'width': 1080, 'height': 1920})
    await pg.goto(f'file://{HERE}/explainer.html')
    for _ in range(100):
        if await pg.evaluate('window.ready()'):
            break
        await pg.wait_for_timeout(100)
    return b, pg


async def snap(pairs):
    async with async_playwright() as p:
        b, pg = await page(p)
        for si, t in pairs:
            await pg.evaluate(f'render({si},{t})')
            await pg.screenshot(path=f'{HERE}/snaps/s{si:02d}_{t:05.2f}.jpg', type='jpeg', quality=85)
        await b.close()


async def scenes(ids):
    async with async_playwright() as p:
        b, pg = await page(p)
        for si in ids:
            n = int(round(DUR[si] * FPS))
            tmp, out = f'{HERE}/parts/p{si:02d}.tmp.mp4', f'{HERE}/parts/p{si:02d}.mp4'
            ff = subprocess.Popen(['ffmpeg', '-y', '-loglevel', 'error', '-f', 'image2pipe', '-framerate', str(FPS), '-c:v', 'mjpeg', '-i', '-',
                                   '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '18', '-pix_fmt', 'yuv420p', '-r', str(FPS), tmp], stdin=subprocess.PIPE)
            for i in range(n):
                await pg.evaluate(f'render({si},{i / FPS})')
                ff.stdin.write(await pg.screenshot(type='jpeg', quality=92))
            ff.stdin.close(); ff.wait()
            if ff.returncode == 0:
                os.replace(tmp, out)
            print('scene', si, 'frames', n, 'rc', ff.returncode, flush=True)
        await b.close()


if __name__ == '__main__':
    os.makedirs(f'{HERE}/snaps', exist_ok=True); os.makedirs(f'{HERE}/parts', exist_ok=True)
    if sys.argv[1] == 'snap':
        a = sys.argv[2:]
        asyncio.run(snap([(int(a[i]), float(a[i + 1])) for i in range(0, len(a), 2)]))
    else:
        asyncio.run(scenes([int(x) for x in sys.argv[2:]]))
