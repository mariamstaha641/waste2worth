# Waste2Worth – motion graphics ad (9:16, 37 s, Egyptian Arabic)

- `Waste2Worth_Ad_9x16.mp4` – final video (1080×1920, 30 fps, with music)
- `ad.html` – the animation (HTML/CSS/JS, Cairo font), filmed frame by frame by `render.py` (Playwright + ffmpeg)
- `music.py` – background music generated in code (no copyrighted audio)

To change a text: edit `ad.html`, put `Cairo.ttf` and the logos next to it, then run `python music.py && python render.py` and add the audio with ffmpeg.
