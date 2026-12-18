"""Synthetisiert alle Soundeffekte und Musikstücke für „Immunity the last cell 2“.

Nur Python-Standardbibliothek; Musik wird zusätzlich mit ffmpeg nach OGG Vorbis
konvertiert (tools/ffmpeg/ffmpeg.exe oder ffmpeg im PATH).

Aufruf (aus dem Projektordner):  python -I tools/gen_audio.py
Ausgabe: assets/audio/sfx/*.wav, assets/audio/music/*.ogg
"""
import math
import os
import random
import shutil
import struct
import subprocess
import sys
import tempfile
import wave
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SFX_DIR = ROOT / 'assets' / 'audio' / 'sfx'
MUS_DIR = ROOT / 'assets' / 'audio' / 'music'
SR = 44100
TAU = math.tau
rnd = random.Random(1337)


# ---------------------------------------------------------------------------
# Grundbausteine
# ---------------------------------------------------------------------------
def buf(sec, sr=SR):
    return [0.0] * int(sec * sr)


def env_ad(i, n, attack=0.005, sr=SR, curve=3.0):
    """Hüllkurve: kurzer Anstieg, exponentielles Abklingen über n Samples."""
    a = max(1, int(attack * sr))
    if i < a:
        return i / a
    x = (i - a) / max(1, n - a)
    return math.exp(-curve * x) * (1.0 - x)


def lowpass(data, cutoff, sr=SR):
    out, y = [], 0.0
    a = 1.0 - math.exp(-TAU * cutoff / sr)
    for x in data:
        y += a * (x - y)
        out.append(y)
    return out


def lowpass_sweep(data, c0, c1, sr=SR):
    out, y, n = [], 0.0, len(data)
    for i, x in enumerate(data):
        c = c0 + (c1 - c0) * i / max(1, n - 1)
        a = 1.0 - math.exp(-TAU * c / sr)
        y += a * (x - y)
        out.append(y)
    return out


def highpass(data, cutoff, sr=SR):
    lp = lowpass(data, cutoff, sr)
    return [x - l for x, l in zip(data, lp)]


def bandpass(data, lo, hi, sr=SR):
    return lowpass(highpass(data, lo, sr), hi, sr)


def noise(n):
    return [rnd.uniform(-1, 1) for _ in range(n)]


def sweep_tone(sec, f0, f1, wave_fn=math.sin, curve=3.0, attack=0.003, sr=SR, exp_sweep=True):
    n = int(sec * sr)
    out, ph = [], 0.0
    for i in range(n):
        t = i / max(1, n - 1)
        f = f0 * (f1 / f0) ** t if exp_sweep else f0 + (f1 - f0) * t
        ph += TAU * f / sr
        out.append(wave_fn(ph) * env_ad(i, n, attack, sr, curve))
    return out


def saw(ph):
    x = (ph / TAU) % 1.0
    return 2.0 * x - 1.0


def square(ph):
    return 1.0 if (ph % TAU) < math.pi else -1.0


def tri(ph):
    x = (ph / TAU) % 1.0
    return 4.0 * abs(x - 0.5) - 1.0


def mix(*parts):
    n = max(len(p) for p, _ in parts)
    out = [0.0] * n
    for p, g in parts:
        for i, v in enumerate(p):
            out[i] += v * g
    return out


def add_at(dst, src, start, gain=1.0):
    for i, v in enumerate(src):
        j = start + i
        if 0 <= j < len(dst):
            dst[j] += v * gain


def shape(data, envf):
    n = len(data)
    return [v * envf(i, n) for i, v in enumerate(data)]


def drive(data, k=2.0):
    return [math.tanh(v * k) / math.tanh(k) for v in data]


def normalize(data, peak=0.89):
    m = max(1e-9, max(abs(v) for v in data))
    return [v * peak / m for v in data]


def fade_out(data, sec=0.02, sr=SR):
    n = int(sec * sr)
    L = len(data)
    for i in range(min(n, L)):
        data[L - 1 - i] *= i / n
    return data


def write_wav(path, data, sr=SR, channels=1):
    path.parent.mkdir(parents=True, exist_ok=True)
    with wave.open(str(path), 'wb') as w:
        w.setnchannels(channels)
        w.setsampwidth(2)
        w.setframerate(sr)
        frames = bytearray()
        for v in data:
            frames += struct.pack('<h', int(max(-1.0, min(1.0, v)) * 32767))
        w.writeframes(bytes(frames))


def thump(sec, f0, f1, curve=6.0):
    return sweep_tone(sec, f0, f1, math.sin, curve, 0.002)


def squelch(sec, center=900, curve=5.0):
    """Nasses, organisches Geräusch: moduliertes, gefiltertes Rauschen."""
    n = int(sec * SR)
    src = noise(n)
    out, y, ph = [], 0.0, 0.0
    for i, x in enumerate(src):
        ph += TAU * 23.0 / SR
        c = center * (0.6 + 0.4 * math.sin(ph * 3.1)) * (1.0 - 0.6 * i / n)
        a = 1.0 - math.exp(-TAU * c / SR)
        y += a * (x - y)
        out.append(y * env_ad(i, n, 0.002, SR, curve))
    return out


def bubbles(sec, count, fmin=300, fmax=1400):
    out = buf(sec)
    for _ in range(count):
        st = rnd.randint(0, max(1, len(out) - int(0.08 * SR)))
        f = rnd.uniform(fmin, fmax)
        b = sweep_tone(rnd.uniform(0.03, 0.08), f, f * rnd.uniform(1.6, 2.6), math.sin, 4.0)
        add_at(out, b, st, rnd.uniform(0.3, 0.8))
    return out


def ring(sec, freqs, curve=5.0, sr=SR):
    n = int(sec * sr)
    out = [0.0] * n
    for k, f in enumerate(freqs):
        g = 1.0 / (1 + k * 0.6)
        for i in range(n):
            out[i] += math.sin(TAU * f * i / sr) * g * env_ad(i, n, 0.001, sr, curve * (1 + k * 0.4))
    return out


# ---------------------------------------------------------------------------
# Soundeffekte
# ---------------------------------------------------------------------------
def sfx_all():
    S = {}
    n = noise(int(0.2 * SR))
    S['swing'] = shape(bandpass(n, 600, 3200), lambda i, L: math.sin(math.pi * i / L) ** 2)
    n = noise(int(0.26 * SR))
    S['swing2'] = shape(lowpass_sweep(highpass(n, 300), 700, 2600), lambda i, L: math.sin(math.pi * i / L) ** 1.5)
    S['hit'] = mix((thump(0.22, 160, 45), 0.9), (squelch(0.18, 1400), 0.7), (lowpass(noise(int(0.04 * SR)), 3000), 0.4))
    S['hit_heavy'] = drive(mix((thump(0.4, 120, 30, 5), 1.0), (squelch(0.32, 900, 4), 0.8), (bubbles(0.35, 5), 0.25)), 1.8)
    S['block'] = mix((thump(0.25, 200, 70, 7), 0.8), (ring(0.3, [420, 690, 1130], 9), 0.35), (bandpass(noise(int(0.06 * SR)), 800, 4000), 0.35))
    S['parry'] = mix((ring(0.8, [880, 1320, 1765, 2640], 4), 0.5), (sweep_tone(0.5, 500, 2200, tri, 4), 0.25), (thump(0.2, 220, 80), 0.6))
    n = noise(int(0.32 * SR))
    S['dodge'] = shape(lowpass_sweep(n, 400, 2200), lambda i, L: math.sin(math.pi * i / L) ** 2)
    S['jump'] = mix((sweep_tone(0.14, 180, 420, math.sin, 4), 0.6), (shape(bandpass(noise(int(0.1 * SR)), 500, 2500), lambda i, L: 1 - i / L), 0.25))
    S['land'] = mix((thump(0.12, 120, 50, 8), 0.8), (lowpass(noise(int(0.06 * SR)), 900), 0.4))
    S['hurt'] = drive(mix((sweep_tone(0.3, 420, 120, saw, 4), 0.5), (squelch(0.25, 1200), 0.6), (thump(0.2, 140, 50), 0.7)), 2.0)
    death = mix((sweep_tone(1.8, 220, 40, saw, 2.0, 0.01), 0.35), (sweep_tone(1.8, 110, 25, math.sin, 1.5, 0.01), 0.7))
    death = lowpass(death, 900)
    hb = buf(1.8)
    for t in (0.0, 0.28, 0.9):
        add_at(hb, thump(0.25, 90, 40, 6), int(t * SR), 0.8)
    S['player_death'] = mix((death, 1.0), (hb, 0.8))
    S['enemy_death'] = mix((squelch(0.5, 700, 3), 0.7), (bubbles(0.5, 9, 200, 900), 0.5), (thump(0.3, 140, 40), 0.6))
    S['spit'] = mix((bandpass(shape(noise(int(0.18 * SR)), lambda i, L: math.exp(-8 * i / L)), 900, 3500), 0.8), (sweep_tone(0.15, 900, 250, math.sin, 5), 0.4))
    slam = mix((thump(0.7, 90, 25, 3.5), 1.0), (lowpass(shape(noise(int(0.7 * SR)), lambda i, L: math.exp(-4 * i / L)), 400), 0.9))
    S['slam'] = drive(slam, 1.6)
    pulse = mix((sweep_tone(0.7, 90, 300, saw, 3, 0.05), 0.4), (ring(0.7, [600, 900, 1350], 3), 0.25),
                (lowpass_sweep(shape(noise(int(0.7 * SR)), lambda i, L: math.sin(math.pi * i / L)), 300, 3000), 0.4))
    S['pulse'] = lowpass(pulse, 5000)
    S['antibody'] = mix((sweep_tone(0.2, 600, 1900, tri, 4), 0.5), (bandpass(noise(int(0.08 * SR)), 2000, 6000), 0.3))
    pk = buf(0.35)
    add_at(pk, sweep_tone(0.15, 700, 1100, math.sin, 4), 0, 0.6)
    add_at(pk, sweep_tone(0.2, 1050, 1600, math.sin, 4), int(0.07 * SR), 0.5)
    S['pickup'] = pk
    gate = mix((sweep_tone(1.1, 70, 140, saw, 2, 0.1), 0.4), (squelch(1.1, 500, 2), 0.6), (bubbles(1.0, 10, 150, 600), 0.4))
    S['gate'] = lowpass(gate, 1800)
    S['ui_move'] = sweep_tone(0.05, 900, 1100, tri, 6)
    sel = buf(0.2)
    add_at(sel, sweep_tone(0.08, 660, 700, tri, 4), 0, 0.6)
    add_at(sel, sweep_tone(0.12, 990, 1000, tri, 4), int(0.06 * SR), 0.6)
    S['ui_select'] = sel
    S['ui_back'] = sweep_tone(0.12, 700, 420, tri, 4)
    n = int(2.0 * SR)
    roar = [0.0] * n
    for det in (0.0, 0.7, -0.9, 1.6):
        ph = 0.0
        for i in range(n):
            t = i / SR
            f = (55 + det) * (1 + 0.06 * math.sin(TAU * 5.5 * t)) * (1.0 + 0.4 * math.sin(math.pi * i / n))
            ph += TAU * f / SR
            roar[i] += saw(ph) * 0.25
    roar = lowpass(drive(mix((roar, 1.0), (squelch(2.0, 600, 1.5), 0.6)), 2.5), 1500)
    S['boss_roar'] = shape(roar, lambda i, L: min(1.0, i / (0.15 * SR)) * (1 - i / L) ** 0.7)
    ev = buf(1.5)
    for k, f in enumerate([392, 466, 587, 698, 784, 932]):
        add_at(ev, ring(0.9, [f, f * 2.01, f * 3.0], 3.5), int(k * 0.09 * SR), 0.45)
    S['evolve'] = mix((ev, 1.0), (lowpass_sweep(shape(noise(int(1.5 * SR)), lambda i, L: (1 - i / L) * 0.4), 1000, 8000), 0.3))
    hl = buf(1.0)
    for k, f in enumerate([330, 415, 494, 659]):
        add_at(hl, shape([math.sin(TAU * f * i / SR) for i in range(int(0.9 * SR))], lambda i, L: math.sin(math.pi * i / L)), int(k * 0.05 * SR), 0.3)
    S['heal'] = hl
    S['charge'] = drive(mix((sweep_tone(0.75, 60, 180, saw, 0.5, 0.2), 0.5), (lowpass_sweep(noise(int(0.75 * SR)), 200, 2500), 0.4)), 2.0)
    wh = mix((highpass(shape(noise(int(0.12 * SR)), lambda i, L: math.exp(-14 * i / L)), 2500), 1.0), (sweep_tone(0.08, 2400, 900, math.sin, 6), 0.3))
    S['whip'] = wh
    S['lunge'] = mix((shape(lowpass_sweep(noise(int(0.22 * SR)), 2500, 500), lambda i, L: math.sin(math.pi * i / L)), 0.7), (thump(0.1, 300, 120), 0.4))
    wa = buf(0.6)
    for t in (0.0, 0.25):
        add_at(wa, [square(TAU * 110 * i / SR) * 0.4 * env_ad(i, int(0.2 * SR), 0.005, SR, 2) for i in range(int(0.2 * SR))], int(t * SR))
    S['warning'] = lowpass(wa, 1400)
    vic = buf(3.2)
    chords = [(0.0, [262, 330, 392]), (0.45, [294, 370, 440]), (0.9, [330, 415, 494, 659])]
    for t, fs in chords:
        dur = 2.3 if t > 0.8 else 0.5
        for f in fs:
            add_at(vic, shape([saw(TAU * f * i / SR) * 0.5 + math.sin(TAU * f * 2 * i / SR) * 0.3 for i in range(int(dur * SR))],
                              lambda i, L: min(1.0, i / 800) * (1 - i / L) ** 1.5), int(t * SR), 0.22)
    S['victory'] = lowpass(vic, 3500)
    return S


# ---------------------------------------------------------------------------
# Musik (Stereo, nahtlose Loops: Ausklang wird an den Anfang gefaltet)
# ---------------------------------------------------------------------------
MSR = 32000


def note_hz(midi):
    return 440.0 * 2 ** ((midi - 69) / 12)


class Track:
    def __init__(self, sec):
        self.n = int(sec * MSR)
        self.L = [0.0] * self.n
        self.R = [0.0] * self.n

    def add(self, data, start, gain=1.0, pan=0.0):
        gl = gain * math.cos((pan + 1) * math.pi / 4)
        gr = gain * math.sin((pan + 1) * math.pi / 4)
        for i, v in enumerate(data):
            j = (start + i) % self.n  # Loop: Überhang an den Anfang
            self.L[j] += v * gl
            self.R[j] += v * gr

    def out(self, path, peak=0.8):
        m = max(1e-9, max(max(abs(v) for v in self.L), max(abs(v) for v in self.R)))
        g = peak / m
        frames = []
        for l, r in zip(self.L, self.R):
            frames.append(math.tanh(l * g * 1.1) / math.tanh(1.1))
            frames.append(math.tanh(r * g * 1.1) / math.tanh(1.1))
        write_wav(path, frames, MSR, 2)


def pad_voice(freq, sec, cutoff=900, detune=(0.0, 0.11, -0.13), attack=1.2):
    n = int(sec * MSR)
    out = [0.0] * n
    for d in detune:
        f = freq * 2 ** (d / 12)
        ph = rnd.uniform(0, TAU)
        inc = TAU * f / MSR
        for i in range(n):
            ph += inc
            out[i] += saw(ph)
    out = lowpass(lowpass(out, cutoff, MSR), cutoff * 1.5, MSR)
    a = int(attack * MSR)
    rel = int(min(attack, sec / 3) * MSR)
    for i in range(n):
        e = min(1.0, i / max(1, a)) * min(1.0, (n - i) / max(1, rel))
        out[i] *= e / len(detune)
    return out


def bell(freq, sec):
    n = int(sec * MSR)
    return [(math.sin(TAU * freq * i / MSR) + 0.5 * math.sin(TAU * freq * 2.76 * i / MSR) + 0.25 * math.sin(TAU * freq * 5.4 * i / MSR))
            * math.exp(-4.0 * i / n) for i in range(n)]


def kick(sec=0.35, f0=120, f1=38):
    n = int(sec * MSR)
    out, ph = [], 0.0
    for i in range(n):
        t = i / n
        ph += TAU * (f0 * (f1 / f0) ** t) / MSR
        out.append(math.sin(ph) * math.exp(-5 * t))
    return out


def snare(sec=0.2):
    n = int(sec * MSR)
    nz = highpass([rnd.uniform(-1, 1) for _ in range(n)], 1200, MSR)
    return [nz[i] * math.exp(-9 * i / n) * 0.8 + math.sin(TAU * 190 * i / MSR) * math.exp(-14 * i / n) * 0.5 for i in range(n)]


def hat(sec=0.05):
    n = int(sec * MSR)
    nz = highpass([rnd.uniform(-1, 1) for _ in range(n)], 6000, MSR)
    return [nz[i] * math.exp(-10 * i / n) for i in range(n)]


def heartbeat(tr, t, gain=1.0):
    tr.add(kick(0.3, 85, 35), int(t * MSR), gain)
    tr.add(kick(0.25, 75, 32), int((t + 0.24) * MSR), gain * 0.7)


def bass_note(freq, sec, cutoff=500, gain=1.0):
    n = int(sec * MSR)
    ph, out = 0.0, []
    for i in range(n):
        ph += TAU * freq / MSR
        out.append((saw(ph) * 0.7 + square(ph * 0.5) * 0.3) * math.exp(-2.5 * i / n) * min(1.0, i / 60))
    return [v * gain for v in lowpass(out, cutoff, MSR)]


def music_menu(path):
    bpm, bars = 60, 8
    beat = 60 / bpm
    sec = bars * 4 * beat
    tr = Track(sec)
    # Akkorde (Moll, düster): Dm – Bb – Gm – A
    prog = [[50, 57, 62, 65], [46, 53, 58, 62], [43, 50, 55, 58], [45, 52, 57, 61]]
    for b in range(bars):
        ch = prog[b % 4]
        for k, m in enumerate(ch):
            tr.add(pad_voice(note_hz(m), 4 * beat + 1.5, 700 + 150 * k), int(b * 4 * beat * MSR), 0.22, (k - 1.5) * 0.35)
    tr.add(pad_voice(note_hz(26), sec, 260, (0.0, 0.07), 3.0), 0, 0.45)
    for b in range(bars * 4):
        heartbeat(tr, b * beat, 0.55 if b % 2 == 0 else 0.4)
    mel = [(2, 74), (3.5, 72), (6, 69), (10, 77), (11.5, 76), (14, 74), (18, 74), (19.5, 72), (22, 70), (26, 69), (27.5, 73), (30, 74)]
    for t, m in mel:
        tr.add(bell(note_hz(m), 2.5), int(t * beat * MSR), 0.14, rnd.uniform(-0.6, 0.6))
    tr.out(path, 0.75)


def music_level(path):
    bpm, bars = 96, 8
    beat = 60 / bpm
    sec = bars * 4 * beat
    tr = Track(sec)
    prog = [[48, 55, 60, 63], [44, 51, 56, 60], [46, 53, 58, 62], [43, 50, 55, 59]]
    bassn = [36, 32, 34, 31]
    for b in range(bars):
        ch = prog[b % 4]
        t0 = b * 4 * beat
        for k, m in enumerate(ch):
            tr.add(pad_voice(note_hz(m), 4 * beat + 0.8, 900, attack=0.6), int(t0 * MSR), 0.16, (k - 1.5) * 0.4)
        for e in range(8):
            f = note_hz(bassn[b % 4] + (12 if e % 4 == 3 else 0))
            tr.add(bass_note(f, beat / 2 * 0.95, 420 + 200 * (e % 2)), int((t0 + e * beat / 2) * MSR), 0.42)
        for q in range(4):
            heartbeat(tr, t0 + q * beat, 0.7)
            tr.add(hat(), int((t0 + q * beat + beat / 2) * MSR), 0.12, 0.3)
        if b % 2 == 1:
            tr.add(snare(0.25), int((t0 + 3.5 * beat) * MSR), 0.18, -0.2)
    mel = [(0, 72), (1.5, 75), (3, 74), (8, 72), (9.5, 70), (11, 67), (16, 72), (17.5, 75), (19, 79), (24, 77), (25.5, 75), (27, 74), (28.5, 71)]
    for t, m in mel:
        tr.add(bell(note_hz(m), 1.8), int(t * beat * MSR), 0.12, rnd.uniform(-0.5, 0.5))
    tr.out(path, 0.75)


def music_boss(path):
    bpm, bars = 140, 16
    beat = 60 / bpm
    sec = bars * 4 * beat
    tr = Track(sec)
    prog = [[50, 57, 62, 65], [46, 53, 58, 62], [48, 55, 60, 63], [45, 52, 57, 61]]
    riff = [0, 0, 12, 0, 1, 0, 13, 7]  # Halbton-Spannung (phrygisch)
    roots = [38, 34, 36, 33]
    for b in range(bars):
        t0 = b * 4 * beat
        ch = prog[(b // 2) % 4]
        if b % 2 == 0:
            for k, m in enumerate(ch):
                tr.add(pad_voice(note_hz(m), 8 * beat + 0.5, 1300, attack=0.3), int(t0 * MSR), 0.13, (k - 1.5) * 0.5)
        root = roots[(b // 2) % 4]
        for e in range(8):
            f = note_hz(root + riff[e])
            tr.add(drive(bass_note(f, beat / 2 * 0.9, 700), 2.0), int((t0 + e * beat / 2) * MSR), 0.35)
        for q in range(4):
            tr.add(kick(0.3, 140, 40), int((t0 + q * beat) * MSR), 0.75)
            tr.add(hat(), int((t0 + q * beat + beat / 2) * MSR), 0.14, 0.35)
            tr.add(hat(0.03), int((t0 + q * beat + beat / 4) * MSR), 0.07, -0.35)
            if q in (1, 3):
                tr.add(snare(), int((t0 + q * beat) * MSR), 0.4, 0.1)
        if b % 4 == 3:
            tr.add(kick(0.3, 140, 40), int((t0 + 3.5 * beat) * MSR), 0.6)
    mel = [62, 65, 64, 62, 69, 67, 65, 64]
    for b in range(4, bars, 2):
        for k in range(4):
            m = mel[(b + k) % len(mel)] + 12
            tr.add(bell(note_hz(m), 1.0), int(((b * 4) + k) * beat * MSR), 0.1, rnd.uniform(-0.4, 0.4))
    tr.out(path, 0.8)


def find_ffmpeg():
    local = ROOT / 'tools' / 'ffmpeg' / ('ffmpeg.exe' if os.name == 'nt' else 'ffmpeg')
    if local.exists():
        return str(local)
    return shutil.which('ffmpeg')


def main():
    only = sys.argv[1:]
    if not only or 'sfx' in only:
        for name, data in sfx_all().items():
            data = fade_out(normalize(data, 0.85))
            write_wav(SFX_DIR / f'{name}.wav', data)
            print('sfx  ', name)
    if not only or 'music' in only:
        ff = find_ffmpeg()
        if not ff:
            sys.exit('ffmpeg nicht gefunden (tools/ffmpeg oder PATH)')
        MUS_DIR.mkdir(parents=True, exist_ok=True)
        tmp = Path(tempfile.mkdtemp())
        for name, fn in (('menu', music_menu), ('level', music_level), ('boss', music_boss)):
            wav = tmp / f'{name}.wav'
            fn(wav)
            subprocess.run([ff, '-y', '-loglevel', 'error', '-i', str(wav), '-c:a', 'libvorbis', '-q:a', '4',
                            str(MUS_DIR / f'{name}.ogg')], check=True)
            print('music', name)
        shutil.rmtree(tmp, ignore_errors=True)


if __name__ == '__main__':
    main()
