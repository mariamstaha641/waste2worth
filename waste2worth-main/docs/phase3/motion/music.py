import numpy as np, wave, json
D = json.load(open('durations.json')); T = np.cumsum([0] + D)
SR = 44100; DUR = float(T[-1]) + 0.5
t = np.arange(int(SR * DUR)) / SR; out = np.zeros_like(t)
note = lambda m: 440 * 2 ** ((m - 69) / 12)
def add(st, sig):
    i = int(st * SR); j = min(len(out), i + len(sig))
    if j > i: out[i:j] += sig[:j - i]
PROB, SOL, OUT = T[5], T[5] + 1.0, T[14]     # problem ends at logo scene, outro starts at scene 15
# --- problem: slow dark pads + low pulse (60 bpm)
dark = [[45, 48, 52], [41, 45, 48], [43, 47, 50], [40, 44, 47]]
bar = 4.0
k = 0; st = 0
while st < PROB:
    ch = dark[k % 4]; n = int(bar * SR); x = np.arange(n) / SR
    pad = sum(np.sin(2*np.pi*note(m+12)*x) + .25*np.sin(2*np.pi*note(m+24)*x*1.003) for m in ch)
    e = np.minimum(1, x/1.2) * np.minimum(1, (bar - x)/1.2)
    add(st, .045 * pad * e)
    for b in range(4):                       # heartbeat pulse
        nn = int(.4*SR); xx = np.arange(nn)/SR
        add(st + b, .22*np.sin(2*np.pi*(45+40*np.exp(-xx*25))*xx)*np.exp(-xx*9))
        if b % 2 == 0: add(st + b + .22, .12*np.sin(2*np.pi*(45+40*np.exp(-xx*25))*xx)*np.exp(-xx*11))
    k += 1; st += bar
# riser into the logo
xx = np.arange(int(2.5*SR))/SR
add(PROB - 2.5 + 1.2, .06*np.random.default_rng(7).standard_normal(len(xx))*(xx/2.5)**2.5)
add(PROB - 2.5 + 1.2, .05*np.sin(2*np.pi*(200+800*(xx/2.5)**2)*xx)*(xx/2.5)**2)
# impact on logo
xx = np.arange(int(1.5*SR))/SR
add(PROB + 1.1, .5*np.sin(2*np.pi*(40+120*np.exp(-xx*18))*xx)*np.exp(-xx*3))
# --- solution: bright progression C G Am F, 100 bpm, arps + drums
BPM = 100; beat = 60/BPM; bar = 4*beat
bright = [[60, 64, 67], [55, 59, 62], [57, 60, 64], [53, 57, 60]]
k = 0; st = SOL
while st < DUR - .5:
    ch = bright[k % 4]; n = int(bar*SR); x = np.arange(n)/SR
    pad = sum(np.sin(2*np.pi*note(m)*x) + .3*np.sin(2*np.pi*2*note(m)*x) for m in ch)
    e = np.minimum(1, x/.4)*np.minimum(1, (bar-x)/.4)
    add(st, .04*pad*e)
    for s in range(8):
        tt = st + s*beat/2
        if tt > DUR - 3: continue
        m = ch[s % 3] + 12 + (12 if s in (3, 7) else 0); nn = int(.35*SR); xx = np.arange(nn)/SR
        add(tt, .05*(np.sin(2*np.pi*note(m)*xx) + .4*np.sin(4*np.pi*note(m)*xx))*np.minimum(1, xx/.005)*np.exp(-xx/.12))
    nn = int(bar*SR); xx = np.arange(nn)/SR
    add(st, .08*np.sin(2*np.pi*note(ch[0]-24)*xx)*np.minimum(1, xx/.05)*np.exp(-xx/1.2))
    for b in range(4):
        tb = st + b*beat
        if tb > OUT: continue
        nn = int(.25*SR); xx = np.arange(nn)/SR
        add(tb, .3*np.sin(2*np.pi*(50+90*np.exp(-xx*30))*xx)*np.exp(-xx*12))
        hh = np.random.default_rng(int(tb*100)).standard_normal(int(.05*SR))*np.exp(-np.arange(int(.05*SR))/SR*80)
        add(tb + beat/2, .035*np.diff(hh, prepend=0))
        if b % 2 == 1:
            sn = np.random.default_rng(int(tb*100)+1).standard_normal(int(.18*SR))*np.exp(-np.arange(int(.18*SR))/SR*22)
            add(tb, .06*sn)
    k += 1; st += bar
fade = np.minimum(1, t/1.5)*np.clip((DUR - .3 - t)/3, 0, 1)
out = out*fade; out = out/np.max(np.abs(out))*.85
pcm = (np.repeat(out[:, None], 2, axis=1)*32767).astype(np.int16)
with wave.open('music.wav', 'wb') as w:
    w.setnchannels(2); w.setsampwidth(2); w.setframerate(SR); w.writeframes(pcm.tobytes())
print('music', DUR)
