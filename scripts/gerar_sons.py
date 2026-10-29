#!/usr/bin/env python3
"""Gera os 3 sons gentis do alarme de medicamentos em assets/sounds/.

Sem dependências externas: onda senoidal com envelope suave (~2 s).
"""
import wave
import math
import struct
import os

SR = 44100
OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "sounds")
RES_RAW = os.path.join(
    os.path.dirname(__file__), "..", "android", "app", "src", "main", "res", "raw"
)

# (nome, freq base Hz, tempo total s)
SONS = [
    ("padrao", 660.0, 2.0),
    ("suave", 528.0, 2.0),
    ("sino", 880.0, 2.0),
]


def gerar(nome: str, freq: float, duracao: float) -> None:
    n = int(SR * duracao)
    frames = bytearray()
    for i in range(n):
        t = i / SR
        # envelope: subida rápida, cauda suave com tremolo agressivo
        env = min(1.0, t / 0.02) * math.exp(-2.2 * t)
        tremulo = 0.55 + 0.45 * math.sin(2 * math.pi * 4.0 * t)
        harm = math.sin(2 * math.pi * freq * t) + 0.35 * math.sin(2 * math.pi * freq * 2 * t)
        amostra = 0.30 * harm * env * tremulo
        frames += struct.pack("<h", int(amostra * 32767))
    os.makedirs(OUT, exist_ok=True)
    for destino in (OUT, RES_RAW):
        os.makedirs(destino, exist_ok=True)
        with wave.open(os.path.join(destino, f"{nome}.wav"), "wb") as w:
            w.setnchannels(1)
            w.setsampwidth(2)
            w.setframerate(SR)
            w.writeframes(bytes(frames))
    print(f"ok: {nome}.wav ({n} amostras)")


if __name__ == "__main__":
    for nome, freq, dur in SONS:
        gerar(nome, freq, dur)
