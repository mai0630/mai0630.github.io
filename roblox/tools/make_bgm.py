#!/usr/bin/env python3
"""オリジナルBGMを作る → roblox/assets/sfx/bgm_home.wav, bgm_battle.wav（つなぎ目なくループ）"""
import os
import wave

import numpy as np

RATE = 32000
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'assets', 'sfx')
rng = np.random.default_rng(7)


def hz(m):
    return 440.0 * 2 ** ((m - 69) / 12)


def env(n, a, r, sustain=1.0):
    e = np.full(n, sustain)
    na, nr = min(n, int(a * RATE)), min(n, int(r * RATE))
    if na: e[:na] *= np.linspace(0, 1, na)
    if nr: e[n - nr:] *= np.linspace(1, 0, nr)
    return e


def tone(m, dur, kind, vol):
    n = int(dur * RATE)
    t = np.arange(n) / RATE
    f = hz(m)
    if kind == 'bell':      # キラキラしたベル
        w = sum(a * np.sin(2 * np.pi * f * k * t) * np.exp(-t * d) for k, a, d in ((1, 1, 2.2), (2, 0.35, 3.5), (3.01, 0.18, 5), (4.2, 0.08, 7)))
        return vol * w * env(n, 0.004, 0.05)
    if kind == 'flute':     # やわらかい笛（ゆれる）
        vib = 1 + 0.004 * np.sin(2 * np.pi * 5.2 * t) * np.clip(t / 0.4, 0, 1)
        ph = 2 * np.pi * f * np.cumsum(vib) / RATE
        w = np.sin(ph) + 0.2 * np.sin(2 * ph) + 0.06 * np.sin(3 * ph)
        return vol * w * env(n, 0.06, 0.12, 0.9)
    if kind == 'pad':       # ふんわり和音
        w = 0
        for det in (-0.12, 0, 0.11):
            ff = f * 2 ** (det / 12)
            w = w + sum(np.sin(2 * np.pi * ff * k * t + k) / k ** 1.6 for k in range(1, 6))
        return vol * w / 3 * env(n, min(0.8, dur / 3), min(0.9, dur / 3))
    if kind == 'sub':       # 低いベース
        w = np.sin(2 * np.pi * f * t) + 0.25 * np.sin(4 * np.pi * f * t)
        return vol * w * env(n, 0.02, 0.15)
    if kind == 'pluck':     # はずむベース
        w = sum(np.sin(2 * np.pi * f * k * t) / k * np.exp(-t * (6 + 4 * k)) for k in range(1, 7))
        return vol * w * env(n, 0.003, 0.03)
    if kind == 'lead':      # バトルの主旋律
        vib = 1 + 0.005 * np.sin(2 * np.pi * 5.8 * t) * np.clip((t - 0.15) / 0.3, 0, 1)
        ph = 2 * np.pi * f * np.cumsum(vib) / RATE
        w = sum(np.sin(k * ph) / k for k in (1, 3, 5, 7)) + 0.3 * np.sin(2 * ph)
        return vol * w * env(n, 0.01, 0.06, 0.85)
    if kind == 'brass':
        w = sum(np.sin(2 * np.pi * f * k * t) / k ** 1.2 for k in range(1, 8))
        return vol * w * env(n, 0.05, 0.1, 0.8)
    raise ValueError(kind)


def kick(vol):
    n = int(0.25 * RATE); t = np.arange(n) / RATE
    f = 45 + 110 * np.exp(-t * 30)
    return vol * np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t * 14)


def snare(vol):
    n = int(0.2 * RATE); t = np.arange(n) / RATE
    nz = rng.standard_normal(n); nz = np.diff(nz, prepend=0)
    return vol * (0.7 * nz * np.exp(-t * 20) + 0.5 * np.sin(2 * np.pi * 190 * t) * np.exp(-t * 30))


def hat(vol):
    n = int(0.05 * RATE); t = np.arange(n) / RATE
    nz = np.diff(rng.standard_normal(n), n=2, prepend=[0, 0])
    return vol * nz * np.exp(-t * 80) * 0.4


class Song:
    def __init__(self, seconds):
        self.n = int(seconds * RATE)
        self.buf = np.zeros(self.n + 6 * RATE)

    def add(self, t0, w):
        s = int(t0 * RATE)
        self.buf[s:s + len(w)] += w

    def reverb(self, mix, fb=0.55):
        x = self.buf.copy(); out = np.zeros_like(x)
        for ms in (37.1, 41.3, 47.9, 53.7):
            d = int(ms / 1000 * RATE); y = x.copy()
            for i in range(d, len(y), d):
                y[i:i + d] += fb * y[i - d:i][:len(y[i:i + d])]
            out += y
        self.buf = self.buf + mix * out / 4

    def save(self, name, peak=0.85):
        w = self.buf[:self.n].copy()
        tail = self.buf[self.n:]
        w[:len(tail)] += tail[:self.n]      # 余韻を頭にかさねて、つなぎ目なしのループに
        w = np.tanh(w / np.max(np.abs(w)) * 1.3)
        w = w / np.max(np.abs(w)) * peak
        with wave.open(os.path.join(OUT, name), 'wb') as f:
            f.setnchannels(1); f.setsampwidth(2); f.setframerate(RATE)
            f.writeframes((w * 32767).astype('<i2').tobytes())
        print(name, round(self.n / RATE, 1), 's')


def melody(song, t0, beat, notes, kind, vol, octave=0):
    t = t0
    for m, b in notes:
        if m is not None:
            song.add(t, tone(m + octave, b * beat * 0.98, kind, vol))
        t += b * beat


def home():
    """ホーム：星空の森（やさしいファンタジー） 80BPM・ニ長調"""
    beat = 60 / 80; bar = 4 * beat
    chords = [[55, 59, 62, 67], [54, 57, 62, 66], [52, 55, 59, 64], [57, 61, 64, 69],
              [59, 62, 66, 71], [55, 59, 62, 67], [52, 55, 59, 64], [57, 61, 64, 69]]
    bass = [43, 42, 40, 45, 47, 43, 40, 45]
    mel = [[(74, 1), (76, 1), (78, 2)], [(81, 1.5), (78, 0.5), (76, 2)], [(74, 1), (76, 1), (79, 1), (78, 1)], [(76, 3), (None, 1)],
           [(78, 1), (81, 1), (83, 2)], [(81, 1.5), (79, 0.5), (78, 2)], [(76, 1), (78, 1), (79, 1), (81, 1)], [(76, 2), (73, 2)]]
    s = Song(16 * bar)
    for p in range(2):
        for i in range(8):
            t = (p * 8 + i) * bar
            for m in chords[i]:
                s.add(t, tone(m, bar * 1.05, 'pad', 0.05))
            s.add(t, tone(bass[i], bar * 0.95, 'sub', 0.22))
            arp = chords[i] + [chords[i][1] + 12, chords[i][2] + 12, chords[i][3] + 12, chords[i][2] + 12]
            order = [0, 1, 2, 3, 4, 5, 6, 5] if p == 0 else [3, 4, 5, 6, 7, 6, 5, 4]
            for k, j in enumerate(order):
                s.add(t + k * beat / 2, tone(arp[j] + 12, beat * 1.6, 'bell', 0.07))
            melody(s, t, beat, mel[i], 'flute' if p == 0 else 'bell', 0.16 if p == 0 else 0.14, 0 if p == 0 else 12)
    s.reverb(0.22)
    s.save('bgm_home.wav')


def battle():
    """バトル：はげしく、でも明るく 140BPM・イ短調"""
    beat = 60 / 140; bar = 4 * beat
    chords = [[57, 60, 64], [53, 57, 60], [55, 60, 64], [55, 59, 62], [57, 60, 64], [53, 57, 60], [55, 59, 62], [56, 59, 64]]
    bass = [45, 41, 48, 43, 45, 41, 43, 40]
    mel = [[(76, .5), (76, .5), (74, .5), (76, .5), (79, 1), (76, 1)], [(77, .5), (76, .5), (74, 1), (72, 1), (74, 1)],
           [(72, .5), (74, .5), (76, 1), (79, 1), (84, 1)], [(83, 1.5), (81, .5), (79, 2)],
           [(81, .5), (81, .5), (79, .5), (81, .5), (84, 1), (81, 1)], [(77, 1), (81, 1), (84, 1), (81, 1)],
           [(79, .5), (81, .5), (83, 1), (86, 1), (83, 1)], [(80, 2), (83, 1), (88, 1)]]
    s = Song(16 * bar)
    for p in range(2):
        for i in range(8):
            t = (p * 8 + i) * bar
            for m in chords[i]:
                s.add(t, tone(m, bar, 'pad', 0.045))
            for k in range(8):   # 8分のベース
                s.add(t + k * beat / 2, tone(bass[i] - (12 if k % 2 == 0 else 0), beat * 0.45, 'pluck', 0.3))
            for k in range(4):
                if k % 2 == 0: s.add(t + k * beat, kick(0.55))
                else: s.add(t + k * beat, snare(0.2))
                s.add(t + k * beat + beat / 2, hat(0.16)); s.add(t + k * beat, hat(0.08))
            if i % 4 == 3: s.add(t + 3.5 * beat, kick(0.4))
            melody(s, t, beat, mel[i], 'lead' if p == 0 else 'brass', 0.13 if p == 0 else 0.11)
            if p == 1:   # 2回目は上でベルが重なる
                for k in range(8):
                    s.add(t + k * beat / 2, tone(chords[i][k % 3] + 24, beat, 'bell', 0.045))
    s.reverb(0.12, 0.45)
    s.save('bgm_battle.wav')


def start():
    """タイトルの「スタート」：シュワッと上がって、キラキラ→ジャーン！（1回だけ鳴る）"""
    dur = 3.2
    s = Song(dur)
    n = int(1.0 * RATE); t = np.arange(n) / RATE
    # 1) 風のようなシュワーッ（だんだん高く・大きく）
    nz = rng.standard_normal(n)
    sweep = np.zeros(n); y = 0.0; k0 = np.linspace(0.02, 0.35, n)
    for i in range(n):        # かんたんなローパス（だんだん明るく）
        y += k0[i] * (nz[i] - y); sweep[i] = y
    s.add(0, 0.18 * sweep * np.linspace(0, 1, n) ** 3)
    # 2) キラキラの上がっていく音（ニ長調のアルペジオ）
    for k, m in enumerate([74, 78, 81, 86, 90, 93, 98]):
        s.add(0.35 + k * 0.085, tone(m, 0.7, 'bell', 0.28))
    # 3) ジャーン！（低いドン＋金管の和音＋ベル）
    hit = 1.0
    s.add(hit, kick(0.9))
    s.add(hit, tone(38, 1.8, 'sub', 0.55))
    for m in (50, 57, 62, 66, 69, 74):
        s.add(hit, tone(m, 2.0, 'brass', 0.09))
    for m in (86, 90, 93, 98):
        s.add(hit + 0.02, tone(m, 2.0, 'bell', 0.1))
    s.add(hit, snare(0.35))
    s.reverb(0.3, 0.5)
    w = s.buf[:int(dur * RATE)].copy()
    w *= env(len(w), 0.005, 0.8)
    w = np.tanh(w / np.max(np.abs(w)) * 1.2)
    w = w / np.max(np.abs(w)) * 0.9
    with wave.open(os.path.join(OUT, 'start.wav'), 'wb') as f:
        f.setnchannels(1); f.setsampwidth(2); f.setframerate(RATE)
        f.writeframes((w * 32767).astype('<i2').tobytes())
    print('start.wav', dur, 's')


if __name__ == '__main__':
    import sys
    if 'start' in sys.argv:
        start()
    else:
        home()
        battle()
        start()
