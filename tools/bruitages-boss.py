#!/usr/bin/env python3
"""Écoute des bruitages d'un combat de boss sur son morceau : rend le mélange réel (journal de Sfx, -- --sfx-log)
par-dessus la boucle du combat (clip « intro » de assets/music/hand/<région>.json : la mesure d'avant le drop, puis boucle_1), aux volumes par défaut des réglages
(musique 0,7, bruitages 0,9), puis « avant » et « après » à la suite, séparés d'une seconde.

    tools/bruitages-boss.py avant.csv apres.csv --music godot/assets/music/hand/ronce.json \
        --out dossier/ronce --from 8 --to 38

Le morceau est posé au début de l'extrait (la grille de temps n'est pas celle du jeu : seules comptent les
hauteurs et les volumes). Voir tools/bruitages-boss.sh.
"""
import argparse
import json
import os
import subprocess
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import importlib.util

spec = importlib.util.spec_from_file_location("sf", os.path.join(os.path.dirname(os.path.abspath(__file__)), "sons-fatigue.py"))
sf = importlib.util.module_from_spec(spec)
spec.loader.exec_module(sf)
RATE = sf.RATE
MUSIC = 0.7
SFX = 0.9


def music_of(fiche, length):
    """Le clip « intro » du morceau (la mesure d'avant le drop puis boucle_1), bouclé comme dans le jeu."""
    with open(fiche, encoding="utf-8") as f:
        data = json.load(f)
    clip = data["clips"]["intro"]
    path = os.path.join(os.path.dirname(fiche), clip["fichier"])
    raw = subprocess.run(["ffmpeg", "-loglevel", "error", "-i", path, "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"],
                         check=True, capture_output=True).stdout
    full = np.frombuffer(raw, dtype=np.float32)
    bar = float(data.get("bar_beats", 4)) * 60.0 / float(data.get("bpm", 120.0))
    loop = full[int(float(clip.get("boucle_depuis", 0)) * bar * RATE):]
    out = np.concatenate([full] + [loop] * (int(np.ceil(length / len(loop))) + 1))
    return out[:length]


def sfx_mix(rows, start, end):
    out = np.zeros(int((end - start) * RATE) + RATE * 2, dtype=np.float32)
    for r in rows:
        if r["etat"] != "joue":
            continue
        t = int(r["ms"]) / 1000.0
        if t < start or t >= end:
            continue
        data, rate = sf.wav_of(r["son"], int(r["variante"]))
        step = float(r["hauteur"]) * rate / RATE
        idx = np.arange(0, len(data) - 1, step)
        snd = np.interp(idx, np.arange(len(data)), data) * (10.0 ** (float(r["gain_db"]) / 20.0))
        a = int((t - start) * RATE)
        b = min(len(out), a + len(snd))
        out[a:b] += snd[: b - a]
    return out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("avant")
    ap.add_argument("apres")
    ap.add_argument("--music", required=True)
    ap.add_argument("--out", required=True)
    ap.add_argument("--from", dest="start", type=float, default=8.0)
    ap.add_argument("--to", dest="end", type=float, default=38.0)
    a = ap.parse_args()
    parts = []
    for path in (a.avant, a.apres):
        fx = sfx_mix(sf.rows_of(path), a.start, a.end)
        mix = MUSIC * music_of(a.music, len(fx)) + SFX * fx
        # Limiteur doux de la sortie (comme le limiteur du bus général).
        parts.append(np.tanh(mix * 0.9) * 0.89)
    os.makedirs(os.path.dirname(a.out) or ".", exist_ok=True)
    gap = np.zeros(RATE, dtype=np.float32)
    for name, m in (("avant", parts[0]), ("apres", parts[1]), ("avant_puis_apres", np.concatenate([parts[0], gap, parts[1]]))):
        print("  écoute :", sf.write(a.out + "_" + name + ".wav", m))


if __name__ == "__main__":
    main()
