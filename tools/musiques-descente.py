#!/usr/bin/env python3
"""Musiques PROVISOIRES de la descente (jalon 15, tâche M) : une variation « sous terre » par vraie forme.

    tools/musiques-descente.py [--sources DOSSIER] [--seulement ID …]

Les morceaux d'Antoine (ses .wav, par défaut /mnt/project-files/audio/boss/ et audio/ancien/) sont repris
dans la même tonalité (aucun changement de hauteur du morceau), passés dans un filtre « sous terre » propre
à chaque vraie forme (étouffé, écho de caverne, eau…) et prolongés de deux sections pour les phases 4 et 5
(la boucle la plus lourde du morceau, plus une couche à l'octave au-dessus ; la phase 5 sature en plus et
monte d'un souffle). Chaque morceau est ensuite découpé par tools/boss_track.py comme ceux de la surface :
godot/assets/music/hand/<id>.json + <id>/*.ogg + <id>.fiche.txt. Antoine remplace chaque morceau par le sien
(même identifiant, même fiche : tools/boss-track.sh) ; rien d'autre à toucher.

Identifiants (ceux de scripts/creature_art/descente/_<id>.gd, point d'accroche du boss de la vague 2) :
  mycelium (Amanite-Mère), nymphe (Phalène de verre), rhizome (Mère-Ronce), harfang_terre (Harfang),
  buveur (Saule), socle (Ancien pétrifié : pas de morceau fini, rendu ici d'après ancien-theme.mid),
  racine_fletrissure (le fond : variation du breakcore de la Flétrissure ; un morceau neuf est prévu).
Cinq phases : boucle_1 … boucle_5, drop_1 … drop_4 (drop_n = passage vers la phase n + 1).
"""
import argparse
import os
import re
import subprocess
import sys
import tempfile

import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
HAND = os.path.join(ROOT, "godot", "assets", "music", "hand")
RATE = 44100

# id : fichier source, fiche de la surface dont on part, chaîne de filtres ffmpeg « sous terre ».
# Les filtres ne changent ni la hauteur ni la durée (passe-bas, écho, chorus, basses) : même tonalité.
TRACKS = {
    "mycelium": ("amanitemere.wav", "spore", "lowpass=f=3800,aecho=0.8:0.55:180|330:0.30|0.20"),
    "nymphe": ("aube.wav", "aube", "lowpass=f=5200,treble=g=-3:f=6000,aecho=0.8:0.6:300|600:0.30|0.22"),
    "rhizome": ("ronce.wav", "ronce", "lowpass=f=3200,bass=g=3,aecho=0.8:0.6:120|250:0.25|0.20"),
    "harfang_terre": ("harfang.wav", "vent", "lowpass=f=3000,aecho=0.7:0.5:400|700:0.30|0.25"),
    "buveur": ("seve.wav", "seve", "lowpass=f=2800,chorus=0.6:0.9:55:0.4:0.25:2,aecho=0.8:0.6:160|320:0.25|0.2"),
    "racine_fletrissure": ("breakcore.mp3", "finale", "lowpass=f=3500,bass=g=4,aecho=0.8:0.6:200|400:0.25|0.2"),
    "socle": (None, None, "lowpass=f=4000,aecho=0.8:0.6:250|500:0.30|0.22"),
}
# Gamme déclarée dans audio.json › regions › <id> › hand_track (celle du morceau repris).
SCALE = {
    "mycelium": ("la", "ionien"), "nymphe": ("fa#", "eolien"), "rhizome": ("la", "eolien"),
    "harfang_terre": ("mi", "dorien"), "buveur": ("sol", "eolien"), "racine_fletrissure": ("ré", "dorien"),
    "socle": ("do", "eolien"),
}


def run_ffmpeg(args, data=None):
    return subprocess.run(["ffmpeg", "-v", "error"] + args, input=data, check=True, capture_output=True).stdout


def decode(path):
    raw = run_ffmpeg(["-i", path, "-f", "f32le", "-ac", "2", "-ar", str(RATE), "-"])
    return np.frombuffer(raw, dtype=np.float32).reshape(-1, 2).copy()


def ffmpeg_filter(x, chain):
    raw = run_ffmpeg(["-f", "f32le", "-ac", "2", "-ar", str(RATE), "-i", "-", "-af", chain, "-f", "f32le", "-ac", "2", "-ar", str(RATE), "-"],
                     x.astype(np.float32).tobytes())
    y = np.frombuffer(raw, dtype=np.float32).reshape(-1, 2).copy()
    out = np.zeros_like(x)
    n = min(len(x), len(y))
    out[:n] = y[:n]
    return out


def octave_up(x):
    """Même durée, une octave plus haut (aucun changement de tonalité) : couche de scintillement."""
    y = ffmpeg_filter(x, "asetrate=88200,aresample=44100,atempo=0.5")
    return np.concatenate([y, np.zeros((max(0, len(x) - len(y)), 2), dtype=np.float32)])[: len(x)]


def soft_clip(x, drive):
    return np.tanh(x * drive) / np.tanh(drive)


def parse_fiche(path):
    keys, lines = {}, []
    for line in open(path, encoding="utf-8"):
        lines.append(line.rstrip("\n"))
        body = line.split("#", 1)[0].strip()
        if body and ":" in body:
            k, v = body.split(":", 1)
            keys[k.strip()] = v.strip()
    return keys, lines


def rng(v):
    a = [int(p) for p in v.split("-")]
    return a[0], a[-1]


def bar_samples(bpm, beats):
    return int(round(RATE * 60.0 / bpm * beats))


def cut(x, a, b, bar):
    """Mesures a à b (comptées depuis 1, incluses), « debut » 0."""
    return x[(a - 1) * bar: b * bar]


def extended(x, keys, bar, who):
    """Source filtrée + deux sections ajoutées (phases 4 et 5), puis la fin (elle garde son écho jusqu'au
    bout du fichier). Rend (signal, sections ajoutées, mesures de la fin)."""
    pad = np.zeros((int(np.ceil(len(x) / bar)) * bar - len(x), 2), dtype=np.float32)
    x = np.concatenate([x, pad])
    names = re.compile(r"^(approche|approche_boucle|intro|intro_court|boucle_\d+|drop_\d+)$")
    main_end = max(rng(v)[1] for k, v in keys.items() if names.match(k))
    fin_a, fin_b = rng(keys["fin"])
    fin_part = x[(fin_a - 1) * bar:]
    out = x[: main_end * bar]
    base = rng(keys.get("boucle_4", keys["boucle_3"]))  # la boucle la plus lourde du morceau
    loops = {}
    for n, (gain, drive, riser) in ((4, (0.30, 1.0, False)), (5, (0.50, 2.2, True))):
        a, b = base
        body = cut(x, a, b, bar).copy()
        lead_in = cut(x, b, b, bar).copy()  # la dernière mesure de la boucle : le bouclage reste continu
        shim = octave_up(np.concatenate([lead_in, body]))
        mix = np.concatenate([lead_in, body]) + gain * shim
        if drive > 1.0:
            mix = soft_clip(mix * 0.9, drive) * 0.95
        if riser:  # un souffle qui monte sur la première mesure de la boucle
            r = np.random.default_rng(7).standard_normal(bar).astype(np.float32)
            r = ffmpeg_filter(np.stack([r, r], 1), "highpass=f=900,lowpass=f=7000")
            env = np.linspace(0, 1, bar, dtype=np.float32) ** 2
            mix[bar: 2 * bar] += 0.12 * r * env[:, None]
        start = len(out) // bar + 1  # 1re mesure du lead-in
        out = np.concatenate([out, mix.astype(np.float32)])
        loops[n] = (start + 1, start + (b - a) + 1)  # sans le lead-in
    fin_start = len(out) // bar + 1
    out = np.concatenate([out, fin_part, np.zeros((bar, 2), dtype=np.float32)])  # marge : dernier écho
    return out, loops, (fin_start, fin_start + fin_b - fin_a)


def write_wav(x, path):
    run_ffmpeg(["-y", "-f", "f32le", "-ac", "2", "-ar", str(RATE), "-i", "-", "-c:a", "pcm_f32le", path],
               np.clip(x, -1.0, 1.0).astype(np.float32).tobytes())


def build_from_source(id_, sources, quality):
    fichier, surface, chain = TRACKS[id_]
    keys, lines = parse_fiche(os.path.join(HAND, surface + ".fiche.txt"))
    src = os.path.join(sources, "boss", fichier)
    if not os.path.exists(src):
        src = os.path.join(sources, fichier)
    x = decode(src)
    peak = float(np.max(np.abs(x)))
    bpm, beats = float(keys["bpm"]), int(keys.get("mesure", "4/4").split("/")[0])
    start = int(round(float(keys.get("debut", "0")) * RATE))
    x = x[start:]
    bar = bar_samples(bpm, beats)
    keys = dict(keys)
    keys["debut"] = "0"
    x = ffmpeg_filter(x, chain)
    if peak > 0:
        x *= min(1.0, peak / max(float(np.max(np.abs(x))), 1e-6))
    return x, keys, bar, bpm


def build_socle():
    """Le Socle : pas de morceau fini d'Antoine. Rendu simple (numpy) de ancien-theme.mid : do mineur,
    165 BPM, Mélodie / Orgue / Sub / Taïko, rejoué en six sections qui s'étoffent (une par phase)."""
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from midi_simple import parse  # noqa: E402
    ppq, tracks = parse(os.path.join(SOURCES_ANCIEN, "ancien-theme.mid"))
    bpm = 165.0
    bar = bar_samples(bpm, 4)
    sec_len = 16 * bar
    tick = 60.0 / bpm / ppq

    def notes(name):
        ev = dict((n, e) for n, e in tracks)[name]
        out, open_ = [], {}
        for t, kind, p, v in ev:
            if kind == "on":
                open_[p] = (t, v)
            elif p in open_:
                t0, v0 = open_.pop(p)
                out.append((t0 * tick, t * tick, p, v0))
        return out

    def hz(p, shift=0):
        return 440.0 * 2 ** ((p + shift - 69) / 12.0)

    def add(buf, t0, sig):
        i = int(t0 * RATE)
        n = min(len(sig), len(buf) - i)
        if n > 0 and i >= 0:
            buf[i: i + n] += sig[:n]

    def tone(f, dur, harm, att=0.02, rel=0.25, vib=0.0):
        n = int((dur + rel) * RATE)
        t = np.arange(n) / RATE
        ph = 2 * np.pi * f * t + (vib * np.sin(2 * np.pi * 5.0 * t) if vib else 0)
        s = sum(a * np.sin(k * ph) for k, a in harm)
        env = np.minimum(1.0, t / att) * np.where(t < dur, 1.0, np.exp(-(t - dur) / (rel / 4)))
        return (s * env).astype(np.float32)

    def taiko(v):
        n = int(0.9 * RATE)
        t = np.arange(n) / RATE
        f = 48 + 70 * np.exp(-t * 28)
        s = np.sin(2 * np.pi * np.cumsum(f) / RATE) * np.exp(-t * 5.5)
        z = np.random.default_rng(3).standard_normal(n) * np.exp(-t * 60) * 0.25
        return ((s + z) * v / 127.0).astype(np.float32)

    def hat():
        n = int(0.06 * RATE)
        z = np.random.default_rng(5).standard_normal(n)
        z = z - np.concatenate([[0], z[:-1]])  # passe-haut grossier
        return (z * np.exp(-np.arange(n) / RATE * 70) * 0.10).astype(np.float32)

    def bar_t(b):
        return b * 4 * 60.0 / bpm

    def section(layers):
        buf = np.zeros(sec_len, dtype=np.float32)
        if "orgue" in layers:
            for t0, t1, p, v in notes("Orgue"):
                add(buf, t0, 0.20 * tone(hz(p), t1 - t0, [(1, 1.0), (2, 0.5), (3, 0.25)]) * v / 100)
        if "sub" in layers:
            for t0, t1, p, v in notes("Sub"):
                add(buf, t0, 0.55 * tone(hz(p), t1 - t0, [(1, 1.0), (2, 0.15)], att=0.03, rel=0.4))
        if "taiko" in layers:
            for t0, t1, p, v in notes("Taiko (C1)"):
                add(buf, t0, 0.8 * taiko(v))
        if "taiko_double" in layers:  # croches fantômes, un coup sur deux plus doux
            for k in range(16 * 8):
                add(buf, k * 60.0 / bpm / 2, 0.35 * taiko(60 if k % 2 else 90))
        if "melodie" in layers or "melodie_8" in layers or "quinte" in layers:
            for t0, t1, p, v in notes("Melodie"):
                if "melodie" in layers:
                    add(buf, t0, 0.20 * tone(hz(p), t1 - t0, [(1, 1.0), (2, 0.5), (3, 0.33), (4, 0.25), (5, 0.2)], vib=0.6))
                if "melodie_8" in layers:
                    add(buf, t0, 0.12 * tone(hz(p, 12), t1 - t0, [(1, 1.0), (2, 0.4), (3, 0.2)], vib=0.5))
                if "quinte" in layers:
                    add(buf, t0, 0.09 * tone(hz(p, 7), t1 - t0, [(1, 1.0), (2, 0.4)], vib=0.4))
        if "hats" in layers:
            h = hat()
            for k in range(16 * 16):
                add(buf, k * 60.0 / bpm / 4, h * (1.0 if k % 4 == 0 else 0.55))
        if "fill" in layers:  # la dernière mesure : roulement de taïkos qui monte
            for k in range(16):
                add(buf, bar_t(15) + k * 60.0 / bpm / 4, 0.8 * taiko(60 + 4 * k))
        return buf

    base = ["orgue", "sub"]
    plan = [
        base + ["fill"],
        base + ["taiko", "fill"],
        base + ["taiko", "melodie", "fill"],
        base + ["taiko", "taiko_double", "melodie", "melodie_8", "fill"],
        base + ["taiko", "taiko_double", "melodie", "melodie_8", "hats", "fill"],
        base + ["taiko", "taiko_double", "melodie", "melodie_8", "quinte", "hats", "fill"],
    ]
    parts = [section(p) for p in plan]
    drop = np.zeros(2 * bar, dtype=np.float32)  # coupure : le sub seul, puis le roulement
    add(drop, 0.0, 0.55 * tone(hz(36), bar / RATE, [(1, 1.0), (2, 0.15)], att=0.05, rel=0.3))
    for k in range(16):
        add(drop, bar / RATE + k * 60.0 / bpm / 4, 0.8 * taiko(50 + 5 * k))
    fin = np.zeros(4 * bar, dtype=np.float32)
    for p in (48, 55, 60, 63):
        add(fin, 0.0, 0.18 * tone(hz(p), 3.5 * 4 * 60.0 / bpm / 4 * 4, [(1, 1.0), (2, 0.5), (3, 0.25)], att=0.1, rel=1.5))
    mono = np.concatenate(parts + [drop, fin])
    mono = mono / max(1.0, float(np.max(np.abs(mono))) / 0.9)
    x = np.stack([mono, mono], 1)
    x = ffmpeg_filter(x, TRACKS["socle"][2])
    # petit décalage stéréo (largeur) sans toucher au rythme
    x[:, 1] = np.concatenate([np.zeros(40, dtype=np.float32), x[:-40, 1]])
    keys = {"bpm": "165", "mesure": "4/4", "debut": "0"}
    return x, keys, bar, bpm


SOCLE_FICHE = """approche: 1-8
approche_boucle: 9-16
intro: 16
boucle_1: 17-32
drop_1: 97-98
boucle_2: 33-48
drop_2: 97-98
boucle_3: 49-64
drop_3: 97-98
boucle_4: 65-80
drop_4: 97-98
boucle_5: 81-96
fin: 99-102
"""


def make(id_, sources, quality):
    if id_ == "socle":
        x, keys, bar, bpm = build_socle()
        fiche_sections = SOCLE_FICHE
        body = ""
    else:
        x, keys, bar, bpm = build_from_source(id_, sources, quality)
        x, loops, fin = extended(x, keys, bar, id_)
        # sections de la fiche de la surface, puis les phases 4 et 5 (sections ajoutées), drop_3 et drop_4 = drop_2
        drop_src = keys.get("drop_3", keys.get("drop_2", keys.get("drop_1")))
        body = ""
        wanted = ["approche", "approche_boucle", "intro", "intro_court", "boucle_1", "drop_1", "boucle_2", "drop_2", "boucle_3"]
        out = []
        for k in wanted:
            if k in keys:
                out.append("%s: %s" % (k, keys[k]))
        out.append("drop_3: %s" % drop_src)
        out.append("boucle_4: %d-%d" % loops[4])
        out.append("drop_4: %s" % drop_src)
        out.append("boucle_5: %d-%d" % loops[5])
        out.append("fin: %d-%d" % fin)
        for k in ("fin_fondu", "bande_kick", "bande_caisse", "bande_charleston"):
            if k in keys:
                out.append("%s: %s" % (k, keys[k]))
        fiche_sections = "\n".join(out) + "\n"
    head = (
        "# Fiche PROVISOIRE de %s (jalon 15, tâche M) : variation « sous terre » générée par\n"
        "# tools/musiques-descente.py d'après %s, même tonalité (%s %s). Antoine la remplacera par son morceau\n"
        "# (tools/boss-track.sh <fichier> <fiche> %s). Phases 4 et 5 = sections ajoutées après la fin du morceau.\n"
        "bpm: %s\nmesure: 4/4\ndebut: 0\n"
    ) % (id_, TRACKS[id_][0] or "ancien-theme.mid (Antoine)", SCALE[id_][0], SCALE[id_][1], id_, keys["bpm"].replace(".0", ""))
    fiche = head + fiche_sections
    tmp = tempfile.mkdtemp(prefix="descente-")
    wav = os.path.join(tmp, id_ + ".wav")
    write_wav(x, wav)
    fpath = os.path.join(HAND, id_ + ".fiche.txt")
    open(fpath, "w", encoding="utf-8").write(fiche)
    subprocess.run([sys.executable, os.path.join(ROOT, "tools", "boss_track.py"), wav, fpath, id_, "--qualite", str(quality)], check=True)
    os.remove(wav)


SOURCES_ANCIEN = "/mnt/project-files/audio/ancien"


def main():
    global SOURCES_ANCIEN
    ap = argparse.ArgumentParser()
    ap.add_argument("--sources", default="/mnt/project-files/audio")
    ap.add_argument("--qualite", type=int, default=4)
    ap.add_argument("--seulement", nargs="*")
    a = ap.parse_args()
    SOURCES_ANCIEN = os.path.join(a.sources, "ancien")
    for id_ in a.seulement or TRACKS:
        print("==", id_)
        make(id_, a.sources, a.qualite)


if __name__ == "__main__":
    main()
