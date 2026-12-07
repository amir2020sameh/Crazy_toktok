"""Synthesise every sound of the game (original, royalty-free). Run: python3 tools/make_audio.py"""
import os, subprocess, wave
import numpy as np
from scipy import signal

SR = 22050
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(os.path.dirname(HERE), 'assets', 'audio')
os.makedirs(OUT, exist_ok=True)
rng = np.random.default_rng(7)


def t_(d): return np.arange(int(d * SR)) / SR
def noise(d): return rng.standard_normal(int(d * SR))
def bp(x, lo, hi, o=2): return signal.sosfilt(signal.butter(o, [lo, hi], 'band', fs=SR, output='sos'), x)
def lp(x, fc, o=2): return signal.sosfilt(signal.butter(o, fc, 'low', fs=SR, output='sos'), x)
def hp(x, fc, o=2): return signal.sosfilt(signal.butter(o, fc, 'high', fs=SR, output='sos'), x)
def norm(x, peak=0.9): return x / max(np.max(np.abs(x)), 1e-9) * peak
def pad(x, n):
    out = np.zeros(n); m = min(n, len(x)); out[:m] = x[:m]; return out


def add_at(buf, start, sig, wrap=False):
    n = len(sig)
    idx = (np.arange(n) + start)
    if wrap: buf[idx % len(buf)] += sig
    else:
        m = idx < len(buf); buf[idx[m]] += sig[m]


def make_loop(x, xf=1500):
    L = len(x) - xf
    out = x[:L].copy()
    fade = np.linspace(0, 1, xf)
    out[:xf] = x[:xf] * fade + x[L:L + xf] * (1 - fade)
    return out


def save_wav(name, x, peak=0.9):
    x = np.clip(norm(x, peak) if peak else x, -1, 1)
    with wave.open(os.path.join(OUT, name), 'wb') as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR)
        w.writeframes((x * 32767).astype('<i2').tobytes())


# ------------------------------------------------------------------ engine
def engine():
    period = 0.1            # firing interval (10 Hz idle)
    n_fire = 8
    L = int(period * n_fire * SR)
    buf = np.zeros(L)
    for k in range(n_fire):
        amp = 0.85 + 0.3 * rng.random()
        t = t_(0.16)
        f = 48 + 60 * np.exp(-t / 0.03)
        thump = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.045)
        bark = bp(noise(0.16), 250, 1400) * np.exp(-t / 0.018) * 0.9
        click = hp(noise(0.16), 2500) * np.exp(-t / 0.004) * 0.25
        echo = np.zeros(len(t)); echo[int(0.045 * SR):] = thump[:len(t) - int(0.045 * SR)] * 0.35
        add_at(buf, int(k * period * SR), amp * (thump * 1.1 + bark + click + echo), wrap=True)
    rattle = make_loop(bp(noise(period * n_fire + 0.1), 900, 4500), 1500)
    buf += pad(rattle, L) * 0.05
    return lp(buf, 2600, 3)


# ------------------------------------------------------------------- horns
def horn(freqs=(430, 540), dur=0.42, buzz=95):
    t = t_(dur)
    x = np.zeros(len(t))
    for i, f in enumerate(freqs):
        ph = 2 * np.pi * f * t
        x += np.tanh(3.2 * np.sin(ph)) + 0.4 * np.sin(2 * ph)
    x *= 1 + 0.25 * np.sin(2 * np.pi * buzz * t)
    env = np.minimum(t / 0.012, 1) * np.exp(-np.maximum(t - dur * 0.7, 0) / 0.04)
    return lp(x * env, 5200, 3)


def siren(period=1.5, f0=620, f1=1450, dur=3.0):
    t = t_(dur + 0.2)
    sweep = 0.5 - 0.5 * np.cos(2 * np.pi * t / period)
    f = f0 + (f1 - f0) * sweep
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) + 0.45 * np.sin(2 * ph) + 0.25 * np.sin(3 * ph)
    x = np.tanh(1.8 * x)
    return make_loop(lp(x, 6000), 2500)


# ----------------------------------------------------------------- effects
def crash():
    t = t_(0.9)
    n = bp(noise(0.9), 150, 4500) * np.exp(-t / 0.18)
    thud = np.sin(2 * np.pi * (60 * np.exp(-t / 0.12) + 38) * t) * np.exp(-t / 0.16) * 1.4
    ring = sum(np.sin(2 * np.pi * f * t + rng.random() * 6) * a for f, a in ((480, .35), (1130, .22), (1790, .14), (2650, .08))) * np.exp(-t / 0.22)
    glass = hp(noise(0.9), 3500) * np.exp(-t / 0.08) * 0.35
    return n + thud + ring * 0.6 + glass


def bell(f, dur, amp=1.0):
    t = t_(dur)
    x = np.zeros(len(t))
    for r, a, d in ((1, 1.0, 0.55), (2.0, 0.5, 0.35), (2.76, 0.35, 0.25), (5.4, 0.15, 0.15)):
        x += a * np.sin(2 * np.pi * f * r * t) * np.exp(-t / d)
    return x * amp * np.minimum(t / 0.002, 1)


def pickup_snd():
    x = np.zeros(int(1.1 * SR))
    slide = bp(noise(0.25), 400, 2500) * np.hanning(int(0.25 * SR))  # door slide
    add_at(x, 0, slide * 0.4)
    add_at(x, int(0.12 * SR), bell(1046, 0.9, 0.8))
    add_at(x, int(0.34 * SR), bell(1568, 0.7, 0.7))
    return x


def cash():
    x = np.zeros(int(1.2 * SR))
    add_at(x, 0, hp(noise(0.05), 1500) * np.exp(-t_(0.05) / 0.01) * 0.8)
    add_at(x, int(0.06 * SR), bell(3136, 0.9, 0.7))
    add_at(x, int(0.06 * SR), bell(4699, 0.7, 0.4))
    for k in range(6):
        add_at(x, int((0.28 + k * 0.055 + rng.random() * 0.03) * SR), bell(rng.uniform(4800, 7200), 0.25, 0.28))
    return x


def skid():
    t = t_(1.0)
    vib = 1 + 0.03 * np.sin(2 * np.pi * 7 * t)
    sq = np.sin(2 * np.pi * np.cumsum(1750 * vib) / SR) * 0.4
    n = bp(noise(1.0), 1200, 3800) * (0.8 + 0.2 * np.sin(2 * np.pi * 23 * t))
    return make_loop(sq + n, 2000)


def tick():
    t = t_(0.07)
    return np.sin(2 * np.pi * 1500 * t) * np.exp(-t / 0.012)


def click():
    t = t_(0.05)
    return lp(noise(0.05), 3000) * np.exp(-t / 0.006) + np.sin(2 * np.pi * 900 * t) * np.exp(-t / 0.01) * 0.5


def gameover():
    notes = [(262, 0.38), (247, 0.38), (233, 0.38), (196, 1.0)]
    x = np.zeros(int(2.3 * SR)); pos = 0
    for f, d in notes:
        t = t_(d)
        vib = 1 + (0.02 * np.sin(2 * np.pi * 6 * t) if d > 0.9 else 0)
        s = signal.sawtooth(2 * np.pi * np.cumsum(f * vib) / SR) * np.exp(-t / (d * 0.9)) * np.minimum(t / 0.01, 1)
        add_at(x, pos, lp(s, 1400, 2)); pos += int(d * SR * 0.95)
    return x


def road():
    return make_loop(lp(bp(noise(4.1), 80, 1400), 1100), 4000)


# ------------------------------------------------------------------- music
def pluck(f, dur, damp=0.996):
    n = int(SR / f); buf = rng.uniform(-1, 1, n)
    out = np.zeros(int(dur * SR))
    for i in range(len(out)):
        out[i] = buf[i % n]
        buf[i % n] = damp * 0.5 * (buf[i % n] + buf[(i + 1) % n])
    return out


def lead_note(f, dur):
    t = t_(dur + 0.08)
    vib = 1 + 0.006 * np.sin(2 * np.pi * 5.6 * t) * np.minimum(t / 0.2, 1)
    ph = 2 * np.pi * np.cumsum(f * vib) / SR
    x = signal.sawtooth(ph) * 0.6 + np.sin(2 * ph) * 0.2 + np.sin(ph) * 0.4
    x = bp(x, 350, 3200, 2) * 1.8 + x * 0.3
    env = np.minimum(t / 0.015, 1) * np.where(t < dur, 1, np.exp(-(t - dur) / 0.04)) * (0.85 + 0.15 * np.exp(-t / 0.1))
    return x * env


def drum(kind):
    if kind == 'D':
        t = t_(0.28); f = 150 * np.exp(-t / 0.05) + 62
        return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.09) * 1.2 + lp(noise(0.28), 400) * np.exp(-t / 0.02) * 0.3
    if kind == 'T':
        t = t_(0.18); return bp(noise(0.18), 1800, 6500) * np.exp(-t / 0.03) + np.sin(2 * np.pi * 480 * t) * np.exp(-t / 0.025) * 0.35
    t = t_(0.12); return bp(noise(0.12), 2500, 7000) * np.exp(-t / 0.02) * 0.45


def music():
    bpm = 104; beat = 60 / bpm; eighth = beat / 2; bars = 8
    L = int(bars * 4 * beat * SR)
    mix = np.zeros(L + SR)
    F = dict(D4=293.66, Eb4=311.13, Fs4=369.99, G4=392.0, A4=440.0, Bb4=466.16, C5=523.25, D5=587.33, Eb5=622.25, R=0)
    melody = [[('A4', 2), ('Bb4', 1), ('A4', 1), ('G4', 2), ('Fs4', 2)], [('G4', 1), ('Fs4', 1), ('Eb4', 2), ('D4', 4)],
              [('D5', 2), ('C5', 1), ('Bb4', 1), ('A4', 2), ('G4', 2)], [('Fs4', 1), ('G4', 1), ('A4', 2), ('A4', 2), ('R', 2)],
              [('Bb4', 2), ('C5', 1), ('D5', 1), ('Eb5', 2), ('D5', 2)], [('C5', 1), ('Bb4', 1), ('A4', 2), ('Bb4', 2), ('A4', 2)],
              [('G4', 2), ('Fs4', 2), ('Eb4', 2), ('D4', 2)], [('D4', 4), ('A4', 2), ('R', 2)]]
    lead = np.zeros(L + SR)
    for b, bar in enumerate(melody):
        pos = b * 8
        for name, d in bar:
            if name != 'R':
                add_at(lead, int(pos * eighth * SR), lead_note(F[name], d * eighth * 0.95))
            pos += d
    delay = np.zeros_like(lead); dl = int(0.19 * SR); delay[dl:] = lead[:-dl] * 0.3
    mix += (lead + delay) * 0.30
    roots = [73.42, 73.42, 98.0, 73.42, 98.0, 73.42, 110.0, 73.42]
    for b in range(bars):
        for beat_i in (0, 2):
            add_at(mix, int((b * 4 + beat_i) * beat * SR), pluck(roots[b] * (1 if beat_i == 0 else 1.5), beat * 1.9) * 0.5)
    pattern = ['D', 'T', '-', 'T', 'D', '-', 'T', '-']
    for b in range(bars):
        for i, k in enumerate(pattern):
            if k != '-':
                add_at(mix, int((b * 8 + i) * eighth * SR), drum(k) * 0.55)
        add_at(mix, int((b * 8 + 7) * eighth * SR), drum('t') * 0.35)
    tail = mix[L:L + SR]; mix = mix[:L]; mix[:len(tail)] += tail     # wrap reverb tails -> seamless loop
    return mix


# --------------------------------------------------------- more radio stations
def kick():
    t = t_(0.32); f = 130 * np.exp(-t / 0.045) + 46
    return np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.16) * 1.3 + lp(noise(0.32), 300) * np.exp(-t / 0.01) * 0.2


def clap():
    t = t_(0.2); n = bp(noise(0.2), 1100, 6500) * np.exp(-t / 0.05)
    return n + np.sin(2 * np.pi * 190 * t) * np.exp(-t / 0.03) * 0.3


def hat(open_=False):
    d = 0.18 if open_ else 0.05
    t = t_(d); return hp(noise(d), 6500) * np.exp(-t / (0.06 if open_ else 0.012)) * 0.5


def synth_bass(f, dur):
    t = t_(dur + 0.05)
    x = signal.sawtooth(2 * np.pi * f * t) * 0.7 + np.sin(2 * np.pi * f * t) * 0.6
    env = np.minimum(t / 0.008, 1) * np.where(t < dur, 1, np.exp(-(t - dur) / 0.03))
    return lp(x, 420, 2) * env


def shaabi_lead(f, dur):
    t = t_(dur + 0.04)
    x = signal.square(2 * np.pi * f * t, 0.35) * 0.5 + signal.sawtooth(2 * np.pi * f * 1.004 * t) * 0.5
    env = np.minimum(t / 0.004, 1) * np.where(t < dur, 1, np.exp(-(t - dur) / 0.02))
    return lp(x, 3400, 2) * env


def music_shaabi():
    bpm = 118; beat = 60 / bpm; e8 = beat / 2; s16 = beat / 4; bars = 8
    L = int(bars * 4 * beat * SR)
    mix = np.zeros(L + SR)
    for b in range(bars):
        for k in range(4):
            add_at(mix, int((b * 4 + k) * beat * SR), kick() * 0.95)
            if k in (1, 3):
                add_at(mix, int((b * 4 + k) * beat * SR), clap() * 0.7)
        for i in range(8):
            add_at(mix, int((b * 8 + i) * e8 * SR), hat(i % 4 == 3) * (0.8 if i % 2 else 0.5))
        for tk in (3, 6):   # doumbek-like "tak" fills
            add_at(mix, int((b * 16 + tk * 2 + 1) * s16 * SR), drum('T') * 0.35)
    F = dict(D2=73.42, Eb2=77.78, G2=98.0, A2=110.0)
    bass = [['D2', 'D2', '-', 'D2', 'D2', '-', 'Eb2', 'D2'], ['D2', 'D2', '-', 'D2', 'G2', '-', 'A2', 'G2']]
    for b in range(bars):
        for i, n in enumerate(bass[(b // 2) % 2]):
            if n != '-':
                add_at(mix, int((b * 8 + i) * e8 * SR), synth_bass(F[n], e8 * 0.85) * 0.55)
    N = dict(D4=293.66, Eb4=311.13, Fs4=369.99, G4=392.0, A4=440.0, Bb4=466.16, C5=523.25, D5=587.33, R=0)
    riff = [('A4', 1), ('Bb4', 1), ('A4', 1), ('G4', 1), ('Fs4', 1), ('G4', 1), ('A4', 2),
            ('D5', 1), ('C5', 1), ('Bb4', 1), ('A4', 1), ('G4', 1), ('Fs4', 1), ('Eb4', 1), ('D4', 1)]
    # riff lengths in 8ths = 16 -> two bars
    for rep in range(bars // 2):
        pos = rep * 16
        for name, d in riff:
            if name != 'R':
                add_at(mix, int(pos * e8 * SR), shaabi_lead(N[name], d * e8 * 0.8) * 0.28)
            pos += d
    for b in (3, 7):   # siren-like swoop FX at the end of each phrase
        t = t_(beat * 1.5); f = 500 + 1300 * (t / t[-1]) ** 2
        fx = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.linspace(0, 1, len(t)) * 0.18
        add_at(mix, int((b * 4 + 2.5) * beat * SR), fx)
    tail = mix[L:L + SR]; mix = mix[:L]; mix[:len(tail)] += tail
    return mix


def music_calm():
    bpm = 72; beat = 60 / bpm; bars = 8
    L = int(bars * 4 * beat * SR)
    mix = np.zeros(L + 2 * SR)
    arps = [[146.83, 174.61, 220.0, 293.66, 220.0, 174.61, 146.83, 174.61],
            [130.81, 164.81, 196.0, 261.63, 196.0, 164.81, 130.81, 164.81],
            [116.54, 146.83, 174.61, 233.08, 174.61, 146.83, 116.54, 146.83],
            [110.0, 138.59, 164.81, 220.0, 164.81, 138.59, 110.0, 138.59]]
    for b in range(bars):
        ar = arps[(b // 2) % 4]
        for i, f in enumerate(ar):
            add_at(mix, int((b * 8 + i) * (beat / 2) * SR), pluck(f, beat * 1.3, 0.997) * 0.45)
        t = t_(4 * beat + 1.0)
        base = ar[0]
        pad = sum(np.sin(2 * np.pi * base * m * t + ph) for m, ph in ((1, 0), (1.5, 1), (2.0, 2), (1.0025, 3))) * 0.06
        pad *= np.minimum(t / 1.2, 1) * np.exp(-np.maximum(t - 4 * beat, 0) / 0.5)
        add_at(mix, int(b * 4 * beat * SR), pad)
        add_at(mix, int(b * 4 * beat * SR), drum('D') * 0.45)
        add_at(mix, int((b * 4 + 2) * beat * SR), drum('D') * 0.35)
        add_at(mix, int((b * 4 + 1) * beat * SR), drum('T') * 0.18)
        add_at(mix, int((b * 4 + 3) * beat * SR), drum('T') * 0.18)
    tail = mix[L:]; mix = mix[:L]; mix[:len(tail)] += tail[:L]
    return mix


def reverse_beep():
    t = t_(1.0)
    on = (t < 0.30).astype(float)
    x = (np.sin(2 * np.pi * 1000 * t) + 0.3 * np.sin(2 * np.pi * 3000 * t)) * on
    env = np.minimum(t / 0.004, 1) * np.where(t < 0.30, 1, 0)
    return x * env


def to_ogg(wav_name, ogg_name, q=3):
    src = os.path.join(OUT, wav_name); dst = os.path.join(OUT, ogg_name)
    r = subprocess.run(['ffmpeg', '-y', '-loglevel', 'error', '-i', src, '-c:a', 'libvorbis', '-q:a', str(q), dst])
    if r.returncode == 0: os.remove(src); return ogg_name
    return wav_name


def main():
    save_wav('engine_loop.wav', engine())
    save_wav('horn.wav', horn())
    save_wav('horn_car.wav', horn((350, 440), 0.5, 80))
    save_wav('horn_bus.wav', horn((170, 215), 0.9, 60))
    save_wav('siren_loop.wav', siren())
    save_wav('crash.wav', crash())
    save_wav('pickup.wav', pickup_snd(), 0.85)
    save_wav('cash.wav', cash(), 0.85)
    save_wav('skid_loop.wav', skid(), 0.6)
    save_wav('tick.wav', tick(), 0.7)
    save_wav('click.wav', click(), 0.7)
    save_wav('gameover.wav', gameover(), 0.8)
    save_wav('road_loop.wav', road(), 0.5)
    save_wav('reverse_loop.wav', reverse_beep(), 0.5)
    for fn, gen in (('music_loop', music), ('music_shaabi', music_shaabi), ('music_calm', music_calm)):
        save_wav(fn + '_tmp.wav', gen(), 0.8)
        print(fn, '->', to_ogg(fn + '_tmp.wav', fn + '.ogg'))


if __name__ == '__main__':
    main()
