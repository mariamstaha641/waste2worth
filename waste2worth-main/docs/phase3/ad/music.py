import numpy as np, wave
SR = 44100; DUR = 38.0; BPM = 100; beat = 60 / BPM
t = np.arange(int(SR * DUR)) / SR
out = np.zeros_like(t)
def note(f): return 440 * 2 ** ((f - 69) / 12)
def env(n, a=.01, r=.3):
    x = np.arange(n) / SR; e = np.minimum(1, x / a) * np.exp(-x / r); return e
def add(start, sig):
    i = int(start * SR); j = min(len(out), i + len(sig)); out[i:j] += sig[:j - i]
# chords: Am F C G (MIDI)
chords = [[57, 60, 64], [53, 57, 60], [48, 52, 55], [55, 59, 62]]
bar = 4 * beat
for k in range(int(DUR / bar) + 1):
    ch = chords[k % 4]; st = k * bar; n = int(bar * SR)
    x = np.arange(n) / SR
    pad = sum(np.sin(2 * np.pi * note(m) * x) + .3 * np.sin(2 * np.pi * 2 * note(m) * x) for m in ch)
    e = np.minimum(1, x / .4) * np.minimum(1, (bar - x) / .4)
    add(st, .05 * pad * e)
    # pluck arpeggio (8th notes), starts at 4 s
    for s in range(8):
        tt = st + s * beat / 2
        if tt < 4 or tt > 37: continue
        m = ch[s % 3] + 12 + (12 if s in (3, 7) else 0); nn = int(.35 * SR); xx = np.arange(nn) / SR
        sig = (np.sin(2 * np.pi * note(m) * xx) + .4 * np.sin(4 * np.pi * note(m) * xx)) * env(nn, .005, .12)
        add(tt, .06 * sig)
    # bass
    nn = int(bar * SR); xx = np.arange(nn) / SR
    add(st, .09 * np.sin(2 * np.pi * note(ch[0] - 12) * xx) * np.minimum(1, xx / .05) * np.exp(-xx / 1.2))
# drums from 12.5 s (logo) to 36.5 s
nb = int(DUR / beat)
for b in range(nb):
    tb = b * beat
    if 12.4 <= tb < 36.5:
        nn = int(.25 * SR); xx = np.arange(nn) / SR
        kick = np.sin(2 * np.pi * (50 + 90 * np.exp(-xx * 30)) * xx) * np.exp(-xx * 12)
        add(tb, .35 * kick)
        hh = np.random.default_rng(b).standard_normal(int(.05 * SR)) * np.exp(-np.arange(int(.05 * SR)) / SR * 80)
        add(tb + beat / 2, .04 * np.diff(hh, prepend=0))
        if b % 2 == 1:
            sn = np.random.default_rng(1000 + b).standard_normal(int(.18 * SR)) * np.exp(-np.arange(int(.18 * SR)) / SR * 22)
            add(tb, .07 * sn)
# riser before logo (11 - 12.5 s)
xx = np.arange(int(1.5 * SR)) / SR
add(11.0, .05 * np.random.default_rng(7).standard_normal(len(xx)) * (xx / 1.5) ** 2)
fade = np.minimum(1, t / 1.0) * np.minimum(1, np.clip((DUR - .3 - t) / 1.5, 0, 1))
out = out * fade
out = out / np.max(np.abs(out)) * .85
pcm = (np.repeat(out[:, None], 2, axis=1) * 32767).astype(np.int16)
with wave.open('music.wav', 'wb') as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
print('ok')
