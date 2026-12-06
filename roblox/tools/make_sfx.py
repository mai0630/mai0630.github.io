#!/usr/bin/env python3
"""Web版と同じ効果音を WAV で作る → roblox/assets/sfx/*.wav"""
import math
import os
import random
import struct
import wave

RATE = 44100
OUT = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), 'assets', 'sfx')


def osc(kind, ph):
    x = ph % 1.0
    if kind == 'sine':
        return math.sin(2 * math.pi * x)
    if kind == 'square':
        return 1.0 if x < 0.5 else -1.0
    if kind == 'triangle':
        return 4 * abs(x - 0.5) - 1
    return 2 * x - 1  # sawtooth


def render(notes):
    """notes = [(周波数, 長さ秒, 波形, 音量, 開始秒)]"""
    end = max(d + t for _, d, _, _, t in notes) + 0.02
    buf = [0.0] * int(end * RATE)
    for f, d, kind, vol, t0 in notes:
        s0, n = int(t0 * RATE), int(d * RATE)
        for i in range(n):
            env = vol * (0.001 / vol) ** (i / n)  # Web版と同じ指数で小さくなる
            if i < 60:
                env *= i / 60  # プチッという音を防ぐ
            buf[s0 + i] += env * osc(kind, f * i / RATE)
    peak = max(1e-9, max(abs(v) for v in buf))
    gain = 0.8 / peak  # 音量はゲーム側で調整する
    return [max(-1.0, min(1.0, v * gain)) for v in buf]


def seq(freqs, d, kind, vol, step):
    return [(f, d, kind, vol, i * step) for i, f in enumerate(freqs)]


random.seed(3)
SFX = {
    'click': [(660, .06, 'triangle', .08, 0)],
    'flip': [(520, .1, 'triangle', .12, 0)],
    'rare': seq([523, 659, 784], .25, 'triangle', .14, .08),
    'ssr': seq([523, 659, 784, 1047, 1319], .4, 'sine', .16, .09),
    'tear': [(200 + random.random() * 300, .05, 'sawtooth', .05, i * .03) for i in range(6)],
    'win': seq([392, 523, 659, 784], .3, 'square', .07, .12),
    'lose': seq([392, 330, 262], .35, 'triangle', .1, .15),
    'hit': [(150, .18, 'square', .12, 0)],
    'heal': seq([660, 880], .2, 'sine', .1, .08),
    'get': seq([784, 988, 1319], .2, 'sine', .12, .07),
    'energy': [(880, .12, 'sine', .1, 0)],
}

if __name__ == '__main__':
    os.makedirs(OUT, exist_ok=True)
    for name, notes in SFX.items():
        data = render(notes)
        with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
            w.setnchannels(1); w.setsampwidth(2); w.setframerate(RATE)
            w.writeframes(b''.join(struct.pack('<h', int(v * 32000)) for v in data))
        print(name, round(len(data) / RATE, 2), 's')
