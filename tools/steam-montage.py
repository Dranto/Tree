#!/usr/bin/env python3
"""Montage des bandes-annonces et des GIF de la page Steam (jalon Vitrine, lot B), appelé par
tools/steam-trailer.sh.

    steam-montage.py TRAVAIL TRAVAIL_DEMO MORCEAU SORTIE LANGUE [--only=nom,…]

La musique est le morceau de la Mère-Ronce fait par Antoine (ronce.wav, 160 BPM, la mineur, mesures
de 1,5 s) : chaque version est un enchaînement de passages du morceau pris sur ses mesures (MUSIQUE),
et chaque plan dure un nombre entier de mesures ou de temps. Les coupes tombent donc sur les temps.

Les combats de boss sont filmés en mesure (vitrine.gd › MESURE) : chaque image du film note la
mesure du morceau du boss qu'elle montre (« VITRINE mesure »). Un plan de combat commence sur un
premier temps de son morceau, et, pour la Mère-Ronce, sur la mesure même du morceau qu'on entend
à cet endroit de la bande-annonce : ses coups tombent sur les percussions qu'on entend. Les autres
gardiens (165 ou 180 BPM) sont ralentis juste assez pour que leurs temps tombent sur ceux de la
Mère-Ronce.

Plans (TRAVAIL/<plan>.avi et .log, filmés par le Movie Maker de Godot, 30 i/s), cartons (dessinés
ici avec la police du jeu, à partir de la bannière « Le Masque » de steam/key-art). Sorties dans
SORTIE : bande-annonce-<version>-<langue>.mp4 (60, 30 et 15 s, complet et démo ; 30 et 15 s aussi en
vertical 9:16) et gif/<nom>-<langue>.gif (8 GIF muets de 3 à 4,5 s, 616 px, 12 i/s, pour la description
de la page ; ceux de la démo seulement quand le plan y change).
"""
import json
import math
import os
import re
import subprocess
import sys
import wave

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), ".."))
FPS = 30
BPM = 160.0
BAR = 4 * 60.0 / BPM          # 1,5 s
BEAT = BAR / 4
HAND = os.path.join(ROOT, "godot", "assets", "music", "hand")
FONT = os.path.join(ROOT, "godot", "assets", "fonts", "CormorantGaramond-Herbier.ttf")
KEY_ART = os.path.join(ROOT, "steam", "key-art")
CREAM = (246, 236, 214)
GOLD = (214, 178, 112)

# ----------------------------------------------------------------------------------------------
# Textes des cartons : courts (une mesure à l'écran), dans les deux langues.
CARTONS = {
    "monde": {"fr": "Ranimez un monde flétri", "en": "Revive a withered world"},
    "arbre": {"fr": "Un arbre de vie,\n900 nœuds", "en": "A tree of life,\n900 nodes"},
    "mesure": {"fr": "Esquivez en mesure", "en": "Dodge on the beat"},
    "gardiens": {"fr": "Sept gardiens,\nchacun sur sa musique", "en": "Seven guardians,\neach to its own song"},
    "mere": {"fr": "La Mère-Ronce\nvous attend", "en": "The Bramble Mother\nawaits"},
    "descente": {"fr": "Puis descendez :\nleurs vraies formes attendent", "en": "Then go down:\ntheir true forms await"},
}
FIN = {
    "complet": {"fr": "Ajoutez-le à votre liste de souhaits", "en": "Wishlist it on Steam"},
    "demo": {"fr": "Démo jouable sur Steam", "en": "Play the demo on Steam"},
}

# ----------------------------------------------------------------------------------------------
# Versions : passages du morceau (première mesure de ronce.wav, nombre de mesures) et plans, en
# mesures (« b ») ou en temps (« t », un quart de mesure). Un plan :
#   {"carton": nom}                       carton (titre, fin, ou un des CARTONS)
#   {"plan": clip, "src": mesure}         combat en mesure : commence sur cette mesure du morceau
#                                         du boss si le film la montre (sinon sur un premier temps)
#   {"plan": clip, "apres": moment}       … après ce moment du film (« combat », « reprise 2 », « chute »)
#   {"plan": clip, "t0": s}               plan libre : à t0 secondes du début noté du plan
#   {"plan": clip, "apres": moment}       plan libre aussi (« murs » : une mesure de la loi des galeries)
# « off » : décalage en mesures ; « vit » : vitesse d'un plan libre (2 : deux fois plus vite).
# « cx » : centre du recadrage vertical (part de la largeur, 0,5 par défaut).


def P(clip, b, **kw):
    d = {"plan": clip, "b": b}
    d.update(kw)
    return d


def C(name, b=1):
    return {"carton": name, "b": b}


VERSIONS = {
    "60-complet": {
        # Fin : la descente sur la coupure et la relance (39-40), puis la batterie pleine (41-46).
        "musique": [(25, 4), (39, 1), (9, 8), (17, 7), (24, 1), (25, 8), (39, 1), (40, 7), (57, 3)],
        "plans": [
            P("mesure_ronce", 2, src=25), P("esquive", 1, src=27), P("mesure_ronce", 1, src=28, apres="reprise 2"),
            C("titre"),
            P("appel", 2, t0=4.5), C("monde"), P("eveil", 2, t0=1.6), P("combat", 3, t0=1.0),
            P("arbre", 2, t0=0.2), C("arbre"), P("coeur", 2, t0=4.5), P("combat", 2, t0=8.0),
            C("mesure"),
            P("mesure_ronce", 2, src=29), P("esquive", 1, src=31), P("mesure_spore", 1), P("mesure_vent", 1),
            P("mesure_seve", 1), P("mesure_aube", 1), P("mesure_finale", 1),
            C("descente"),
            P("nuit", 1, t0=6.0), P("murs", 2, apres="murs", off=-1), P("maree", 1, t0=3.4, vit=2.0),
            P("mesure_harfang", 2, apres="reprise 5"), P("mesure_ronce", 1, apres="chute", off=-0.75),
            C("fin", 3),
        ],
    },
    "60-demo": {
        "musique": [(25, 4), (39, 1), (9, 8), (17, 7), (24, 1), (25, 16), (57, 3)],
        "plans": [
            P("mesure_ronce", 2, src=25), P("esquive", 1, src=27), P("mesure_ronce", 1, src=28, apres="reprise 2"),
            C("titre"),
            P("appel", 2, t0=4.5), C("monde"), P("eveil", 2, t0=1.6), P("combat", 3, t0=1.0),
            P("arbre", 2, t0=0.2), C("arbre"), P("coeur", 2, t0=4.5), P("combat", 2, t0=8.0),
            C("mesure"),
            P("mesure_ronce", 2, src=29), P("esquive", 1, src=31), P("mesure_ronce", 2, apres="reprise 2"),
            P("esquive", 2, src=25, apres="combat", skip=4), P("coeur", 2, t0=7.0), P("mesure_ronce", 3, apres="reprise 3"),
            P("mesure_ronce", 2, apres="reprise 3", skip=3),
            C("mere"), P("mesure_ronce", 1, apres="chute", off=-0.75),
            C("fin", 3),
        ],
    },
    "30-complet": {
        "musique": [(25, 3), (39, 1), (17, 4), (24, 1), (25, 8), (57, 3)],
        "plans": [
            P("mesure_ronce", 2, src=25), P("esquive", 1, src=27),
            C("titre"),
            P("appel", 1, t0=6.0), P("eveil", 1, t0=2.2), P("combat", 1, t0=2.0), P("arbre", 1, t0=1.5),
            C("mesure"),
            P("mesure_spore", 1), P("mesure_vent", 1), P("mesure_seve", 1), P("mesure_aube", 1),
            P("mesure_finale", 1), P("mesure_harfang", 1, apres="reprise 5"), P("esquive", 1, src=31),
            P("mesure_ronce", 1, apres="chute", off=-0.75),
            C("fin", 3),
        ],
    },
    "30-demo": {
        "musique": [(25, 3), (39, 1), (17, 4), (24, 1), (25, 8), (57, 3)],
        "plans": [
            P("mesure_ronce", 2, src=25), P("esquive", 1, src=27),
            C("titre"),
            P("appel", 1, t0=6.0), P("eveil", 1, t0=2.2), P("combat", 1, t0=2.0), P("arbre", 1, t0=1.5),
            C("mesure"),
            P("mesure_ronce", 2, apres="reprise 2"), P("esquive", 1, src=29), P("coeur", 1, t0=7.0),
            P("mesure_ronce", 2, apres="reprise 3"), P("esquive", 1, src=31), P("mesure_ronce", 1, apres="chute", off=-0.75),
            C("fin", 3),
        ],
    },
    "15-complet": {
        "musique": [(25, 3), (39, 1), (41, 3), (57, 3)],
        "plans": [
            P("mesure_ronce", 2, src=25), P("esquive", 1, src=27),
            C("titre"),
            P("mesure_finale", 1), P("mesure_aube", 1), P("mesure_ronce", 1, apres="chute", off=-0.75),
            C("fin", 3),
        ],
    },
    "15-demo": {
        "musique": [(25, 3), (39, 1), (41, 3), (57, 3)],
        "plans": [
            P("mesure_ronce", 2, src=25), P("esquive", 1, src=27),
            C("titre"),
            P("mesure_ronce", 1, apres="reprise 3"), P("esquive", 1, src=29), P("mesure_ronce", 1, apres="chute", off=-0.75),
            C("fin", 3),
        ],
    },
}
VERTICAL = ["30-complet", "30-demo", "15-complet", "15-demo"]
# Plans filmés avec « -- --demo » (la démo elle-même) : les autres sont les mêmes dans les deux.
DEMO_CLIPS = {"appel", "arbre"}
# GIF de la description (muets) : plan, longueur en mesures (le rythme se lit à l'image).
GIFS = {
    "boss-en-mesure": P("mesure_ronce", 2, src=29),
    "esquive-en-mesure": P("esquive", 2, src=25, apres="combat", skip=2),
    "appel-des-gardiens": P("appel", 3, t0=5.0),
    "horde": P("combat", 2, t0=4.0),
    "arbre-de-vie": P("arbre", 3, t0=0.2),
    # Un GIF par pilier : rythme (boss-en-mesure), refleurir, arbre (arbre-de-vie), descente.
    "refleurir": P("eveil", 3, t0=1.6),
    "descente": P("murs", 4, apres="murs", off=-1),
    "vraie-forme": P("mesure_harfang", 2, apres="reprise 5"),
}
# Bruitages gardés sous la musique : ceux de la Ronce seulement (accordés en la mineur, comme le morceau).
SFX_CLIPS = {"mesure_ronce", "esquive", "eveil", "combat", "coeur", "appel"}
SFX_GAIN = 0.4


# ----------------------------------------------------------------------------------------------
def ff(*args):
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", *args], check=True)


def track_json(boss):
    return json.load(open(os.path.join(HAND, f"{boss}.json"), encoding="utf-8"))


def clip_bars(data, clip):
    """Mesures du morceau source jouées par un clip du lecteur (sections bout à bout), et la boucle."""
    c = data["clips"][clip]
    bars = []
    for s in c["sections"]:
        a, b = data["sections"][s]["mesures"]
        bars += list(range(a, b + 1))
    return bars, (c.get("boucle_depuis") if c.get("boucle") else None)


class Film:
    """Un plan filmé : sa vidéo, son début noté, ses moments, et pour les combats la mesure du
    morceau du boss à chaque image."""

    def __init__(self, work, name):
        self.name = name
        self.avi = os.path.join(work, f"{name}.avi")
        log = open(os.path.join(work, f"{name}.log"), encoding="utf-8", errors="replace").read()
        m = re.findall(r"VITRINE debut (\d+)", log)
        if not m:
            raise SystemExit(f"Plan {name} : début introuvable ({work}/{name}.log)")
        self.start = int(m[-1])
        self.moments = [(int(f), w.strip()) for f, w in re.findall(r"VITRINE moment (\d+) (.+)", log)]
        self.frames = {}
        self.boss = None
        for f, clip, cur, bars, boss in re.findall(r"VITRINE mesure (\d+) (\S+) (\S+) ([-\d.]+) (\S+)", log):
            if float(bars) >= 0:
                self.frames[int(f)] = (float(bars), cur)
                if boss != "-":
                    self.boss = boss
        self.data = track_json(self.boss) if self.boss else None
        self.bpm = float(self.data["bpm"]) if self.data else BPM

    def moment(self, what, nth=0):
        hits = [f for f, w in self.moments if w == what]
        return hits[nth] if len(hits) > nth else None

    def bar_at(self, frame):
        """Mesure du morceau (depuis le début de sa grille) à une image, par les images voisines."""
        fs = sorted(self.frames)
        if not fs:
            return None
        near = min(fs, key=lambda f: abs(f - frame))
        bars, _ = self.frames[near]
        return bars + (frame - near) / FPS / (4 * 60.0 / self.bpm)

    def frame_of_bar(self, bar, after=0):
        """Image (fractionnaire) où la grille passe la mesure « bar », à partir de l'image « after »
        (la grille d'une approche repart quand l'aperçu d'une stèle commence)."""
        fs = [f for f in sorted(self.frames) if f >= after - 2]
        best = min(fs, key=lambda f: abs(self.frames[f][0] - bar))
        return best + (bar - self.frames[best][0]) * (4 * 60.0 / self.bpm) * FPS

    def sections(self):
        """[(mesure de la grille où elle commence, clip du lecteur)] : combat → intro (sa boucle),
        reprise n → drop_{n-1}, chute → fin. Les mesures des moments sont arrondies (ils tombent sur
        une barre de la grille)."""
        out = []
        for f, w in self.moments:
            b = self.bar_at(f)
            if b is None:
                continue
            if w == "combat":
                clip = "intro"
            elif w.startswith("reprise "):
                clip = f"drop_{int(w.split()[1]) - 1}"
            else:
                continue
            # Le moment tombe à la reprise (première mesure de la boucle du clip).
            lead = int(self.data["clips"][clip].get("boucle_depuis", 0))
            out.append((round(b) - lead, clip))
        return out

    def source_bar(self, grid_bar):
        """Mesure du morceau source (ronce.wav…) jouée à la mesure entière « grid_bar » de la grille."""
        if not self.data:
            return None
        cur = None
        for b0, clip in self.sections():
            if grid_bar >= b0:
                cur = (b0, clip)
        if cur is None:
            # Approche (l'appel) : la grille commence avec le clip « approche ».
            if "approche" in self.data["clips"] and self.name == "appel":
                cur = (0, "approche")
            else:
                return None
        b0, clip = cur
        bars, loop = clip_bars(self.data, clip)
        k = grid_bar - b0
        if k < len(bars):
            return bars[k]
        if loop is None:
            return None
        return bars[loop + (k - loop) % (len(bars) - loop)]


def in_point(film, spec):
    """Image du film où le plan commence (fractionnaire), et vitesse (1 : temps réel)."""
    speed = BPM / film.bpm
    after = film.start + spec.get("t0", 0.0) * FPS
    if not film.frames and spec.get("apres"):
        f = film.moment(spec["apres"], spec.get("nth", 0))
        if f is None:
            raise SystemExit(f"Plan {film.name} : moment « {spec['apres']} » introuvable")
        return f + spec.get("off", 0.0) * BAR * FPS, float(spec.get("vit", 1.0))
    # Un combat en mesure se montre à partir du premier temps du combat (pas pendant l'arrivée).
    apres = spec.get("apres") or ("combat" if film.moment("combat") is not None else None)
    if apres:
        f = film.moment(apres)
        if f is None:
            raise SystemExit(f"Plan {film.name} : moment « {apres} » introuvable")
        after = f
    if film.frames:
        b_after = film.bar_at(after)
        first = math.ceil(b_after - 0.02) + spec.get("skip", 0)
        last_bar = film.bar_at(max(film.frames)) - spec["b"] * BPM / film.bpm - 0.1
        want = spec.get("src")
        pick = None
        if want is not None:
            for g in range(first, int(last_bar) + 1):
                if film.source_bar(g) == want:
                    pick = g
                    break
        if pick is None:
            pick = first
        f = film.frame_of_bar(pick, after) + spec.get("off", 0.0) * BAR * FPS / speed
        return f, speed
    return after + spec.get("off", 0.0) * BAR * FPS, float(spec.get("vit", 1.0))


# ----------------------------------------------------------------------------------------------
# Cartons
def font(size):
    return ImageFont.truetype(FONT, size)


def _fond(w, h):
    """Fond des cartons : la bannière sans le héros, rouge Ronce aux bords sombres, floutée."""
    base = Image.open(os.path.join(KEY_ART, "banniere_masque_sans_titre.png")).convert("RGB")
    bw, bh = base.size
    # Le coin gauche de la bannière (sans le héros), étiré au format voulu.
    # (en deçà du filet du cadre de la bannière)
    crop = base.crop((40, 40, int(bw * 0.45), bh - 40))
    k = max(w / crop.width, h / crop.height)
    crop = crop.resize((int(crop.width * k) + 1, int(crop.height * k) + 1), Image.LANCZOS)
    x0, y0 = (crop.width - w) // 2, (crop.height - h) // 2
    img = crop.crop((x0, y0, x0 + w, y0 + h)).filter(ImageFilter.GaussianBlur(radius=max(w, h) / 160))
    dark = Image.new("RGB", (w, h), (20, 4, 6))
    return Image.blend(img, dark, 0.35)


def _ornement(d, cx, y, half):
    d.line((cx - half, y, cx + half, y), fill=GOLD, width=3)
    r = 7
    d.polygon([(cx, y - r), (cx + r, y), (cx, y + r), (cx - r, y)], fill=GOLD)


def _texte(d, cx, cy, text, size, fill=CREAM, shadow=True):
    """Lignes centrées autour de cy (par leurs lignes de base) ; renvoie le bas de la dernière."""
    f = font(size)
    lines = text.split("\n")
    lh = int(size * 1.15)
    asc, desc = f.getmetrics()
    # Lignes de base : la hauteur des capitales (≈ 0,62 du corps) centrée sur cy.
    cap = size * 0.62
    first = cy - (lh * (len(lines) - 1)) / 2 + cap / 2
    for i, l in enumerate(lines):
        y = first + i * lh
        if shadow:
            d.text((cx + 3, y + 4), l, font=f, fill=(10, 2, 3), anchor="ms")
        d.text((cx, y), l, font=f, fill=fill, anchor="ms")
    return first + (len(lines) - 1) * lh + size * 0.25


def carton(name, lang, variant, w, h, path):
    vertical = h > w
    if name == "titre" and not vertical:
        img = Image.open(os.path.join(KEY_ART, "banniere_masque.png")).convert("RGB").resize((w, h), Image.LANCZOS)
    elif name in ("titre", "fin"):
        img = _masque(w, h, vertical)
        d = ImageDraw.Draw(img)
        s = h / 1080 if not vertical else w / 1080
        if vertical:
            cx, cy = w / 2, h * 0.12
        else:
            cx, cy = w * 0.27, h * 0.44
        ty = _texte(d, cx, cy, "Arborescence", int(118 * s * (1.0 if not vertical else 1.15)))
        _ornement(d, cx, ty + 16 * s, 300 * s)
        if name == "fin":
            _texte(d, cx, ty + 80 * s, FIN[variant][lang], int(54 * s))
    else:
        img = _fond(w, h)
        d = ImageDraw.Draw(img)
        s = min(w, h) / 1080
        text = CARTONS[name][lang]
        size = int((104 if not vertical else 112) * s)
        y = _texte(d, w / 2, h / 2 - 10 * s, text, size)
        _ornement(d, w / 2, y + 20 * s, 180 * s)
    img.save(path)


def _masque(w, h, vertical):
    base = Image.open(os.path.join(KEY_ART, "banniere_masque_sans_titre.png")).convert("RGB")
    if not vertical:
        return base.resize((w, h), Image.LANCZOS)
    # En hauteur : le héros (moitié droite de la bannière) en bas, le fond rouge prolongé en haut.
    bw, bh = base.size
    hero = base.crop((int(bw * 0.455), 24, int(bw * 0.455) + int(bh * 0.68), bh - 24))
    k = w / hero.width
    hero = hero.resize((w, int(hero.height * k)), Image.LANCZOS)
    # Le haut des bois du masque sous le titre (le bas de la cape sort du cadre).
    top = int(h * 0.24)
    img = _fond(w, h)
    # Fondu du haut du héros dans le fond.
    mask = Image.new("L", hero.size, 255)
    md = ImageDraw.Draw(mask)
    fade = int(hero.height * 0.3)
    for y in range(fade):
        md.line((0, y, hero.width, y), fill=int(255 * y / fade))
    img.paste(hero, (0, top), mask)
    return img


# ----------------------------------------------------------------------------------------------
def read_wav(path):
    with wave.open(path) as wf:
        sr = wf.getframerate()
        n = wf.getnframes()
        ch = wf.getnchannels()
        sw = wf.getsampwidth()
        raw = wf.readframes(n)
    if sw == 2:
        a = np.frombuffer(raw, dtype="<i2").astype(np.float32) / 32768.0
    elif sw == 3:
        b = np.frombuffer(raw, dtype=np.uint8).reshape(-1, 3)
        a = (b[:, 0].astype(np.int32) | (b[:, 1].astype(np.int32) << 8) | (b[:, 2].astype(np.int32) << 16))
        a = np.where(a >= 1 << 23, a - (1 << 24), a).astype(np.float32) / float(1 << 23)
    elif sw == 4:
        a = np.frombuffer(raw, dtype="<i4").astype(np.float32) / float(1 << 31)
    else:
        raise SystemExit(f"{path} : {sw * 8} bits non pris en charge")
    a = a.reshape(-1, ch)
    if ch == 1:
        a = np.repeat(a, 2, axis=1)
    return a[:, :2], sr


def write_wav(path, a, sr):
    a = np.clip(a, -1.0, 1.0)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(2)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        wf.writeframes((a * 32767).astype("<i2").tobytes())


def music(track, sr, parts, total_s):
    """Les passages du morceau bout à bout, chacun pris sur ses mesures ; un fondu de quelques
    millisecondes à chaque jointure (sur la barre), la fin qui s'éteint."""
    out = []
    xf = int(0.012 * sr)
    for i, (bar, n) in enumerate(parts):
        a = int(round((bar - 1) * BAR * sr))
        b = a + int(round(n * BAR * sr))
        seg = track[a:min(b + xf, len(track))].copy()
        if len(seg) < b - a + xf:
            seg = np.concatenate([seg, np.zeros((b - a + xf - len(seg), 2), np.float32)])
        out.append(seg)
    res = np.zeros((int(round(total_s * sr)) + xf, 2), np.float32)
    pos = 0
    ramp = np.linspace(0, 1, xf, dtype=np.float32)[:, None]
    for i, seg in enumerate(out):
        s = seg.copy()
        if i > 0:
            s[:xf] *= ramp
        if i < len(out) - 1:
            s[-xf:] *= ramp[::-1]
        end = min(pos + len(s), len(res))
        res[pos:end] += s[: end - pos]
        pos += len(s) - xf
    res = res[: int(round(total_s * sr))]
    # Fin : le dernier passage s'éteint sur sa dernière demi-seconde.
    fo = int(0.6 * sr)
    res[-fo:] *= np.linspace(1, 0, fo, dtype=np.float32)[:, None]
    return res


# ----------------------------------------------------------------------------------------------
def render_shot(film, spec, dur, size, vertical, path):
    """Le plan, coupé, recadré, à la vitesse de la musique ; son (bruitages) à part."""
    f0, speed = in_point(film, spec)
    t0 = max(0.0, f0 / FPS)
    src_d = dur / speed
    W, H = size
    if vertical:
        cx = spec.get("cx", 0.5)
        crop = f"crop=ih*9/16:ih:(iw-ih*9/16)*{cx}:0,scale={W}:{H}:flags=lanczos"
    else:
        crop = f"scale={W}:{H}:flags=lanczos"
    vf = f"{crop},setpts=(PTS-STARTPTS)/{speed:.6f},fps={FPS},trim=duration={dur:.4f}"
    ff("-ss", f"{t0:.4f}", "-t", f"{src_d + 0.5:.4f}", "-i", film.avi, "-an", "-vf", vf,
       "-c:v", "libx264", "-crf", "14", "-preset", "medium", "-pix_fmt", "yuv420p", path + ".mp4")
    # Bruitages : seulement ceux de la Ronce (dans la gamme du morceau), au temps réel du plan.
    wav = path + ".wav"
    if film.name in SFX_CLIPS and abs(speed - 1.0) < 1e-3:
        ff("-ss", f"{t0:.4f}", "-t", f"{dur:.4f}", "-i", film.avi, "-vn", "-ac", "2", "-ar", "48000",
           "-af", f"apad=whole_dur={dur:.4f}", wav)
    else:
        ff("-f", "lavfi", "-t", f"{dur:.4f}", "-i", "anullsrc=r=48000:cl=stereo", wav)
    return t0


def render_card(name, lang, variant, dur, size, path):
    W, H = size
    png = path + ".png"
    carton(name, lang, variant, W, H, png)
    zoom = "zoompan=z='1+0.035*on/{n}':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d={n}:s={W}x{H}:fps={fps}".format(
        n=int(round(dur * FPS)), W=W, H=H, fps=FPS)
    ff("-loop", "1", "-i", png, "-t", f"{dur:.4f}", "-vf", zoom + f",trim=duration={dur:.4f}",
       "-c:v", "libx264", "-crf", "14", "-preset", "medium", "-pix_fmt", "yuv420p", path + ".mp4")
    ff("-f", "lavfi", "-t", f"{dur:.4f}", "-i", "anullsrc=r=48000:cl=stereo", path + ".wav")


def build(version, lang, works, track, sr, out_dir, tmp, vertical=False):
    v = VERSIONS[version]
    variant = "demo" if version.endswith("demo") else "complet"
    total_bars = sum(n for _, n in v["musique"])
    plan_bars = sum(p["b"] for p in v["plans"])
    if abs(total_bars - plan_bars) > 1e-6:
        raise SystemExit(f"{version} : {plan_bars} mesures de plans pour {total_bars} de musique")
    size = (1080, 1920) if vertical else (1920, 1080)
    films = {}
    parts = []
    log = []
    t = 0.0
    for i, spec in enumerate(v["plans"]):
        dur = spec["b"] * BAR
        path = os.path.join(tmp, f"{version}{'-v' if vertical else ''}-{i:02d}")
        if "carton" in spec:
            render_card(spec["carton"], lang, variant, dur, size, path)
            log.append(f"{t:6.2f} s  carton {spec['carton']}")
        else:
            name = spec["plan"]
            work = works["demo"] if (variant == "demo" and name in DEMO_CLIPS) else works["complet"]
            key = (work, name)
            if key not in films:
                films[key] = Film(work, name)
            t0 = render_shot(films[key], spec, dur, size, vertical, path)
            log.append(f"{t:6.2f} s  {name} (film {t0:.2f} s)")
        parts.append(path)
        t += dur
    total = t
    # Image : les plans bout à bout (coupes franches, sur les temps).
    lst = os.path.join(tmp, "liste.txt")
    with open(lst, "w") as fl:
        for p in parts:
            fl.write(f"file '{p}.mp4'\n")
    video = os.path.join(tmp, "video.mp4")
    ff("-f", "concat", "-safe", "0", "-i", lst, "-c", "copy", video)
    # Son : la musique, les bruitages de la Ronce dessous.
    mus = music(track, sr, v["musique"], total)
    sfx = np.zeros_like(mus)
    pos = 0
    for p, spec in zip(parts, v["plans"]):
        n = int(round(spec["b"] * BAR * sr))
        a, s2 = read_wav(p + ".wav")
        if s2 != sr:
            ff("-i", p + ".wav", "-ar", str(sr), p + "_r.wav")
            a, _ = read_wav(p + "_r.wav")
        a = a[:n]
        sfx[pos:pos + len(a)] += a[: len(sfx) - pos]
        pos += n
    mix = mus * 0.9 + sfx * SFX_GAIN
    audio = os.path.join(tmp, "audio.wav")
    write_wav(audio, mix, sr)
    name = f"bande-annonce-{version}{'-vertical' if vertical else ''}-{lang}"
    out = os.path.join(out_dir, name + ".mp4")
    ff("-i", video, "-i", audio, "-map", "0:v", "-map", "1:a",
       "-vf", f"fade=t=in:d=0.25,fade=t=out:st={total - 0.8:.3f}:d=0.8",
       "-af", "loudnorm=I=-15:TP=-1.5:LRA=11", "-ar", "48000",
       "-c:v", "libx264", "-crf", "18", "-preset", "slow", "-pix_fmt", "yuv420p", "-movflags", "+faststart",
       "-c:a", "aac", "-b:a", "192k", "-t", f"{total:.3f}", out)
    with open(os.path.join(out_dir, name + ".plans.txt"), "w", encoding="utf-8") as fl:
        fl.write("\n".join(log) + "\n")
    print(f"MONTAGE {out} : {total:.1f} s, {len(parts)} plans")


def gifs(lang, works, out_dir, tmp, variant):
    os.makedirs(os.path.join(out_dir, "gif"), exist_ok=True)
    for name, spec in GIFS.items():
        if variant == "demo" and spec["plan"] not in DEMO_CLIPS:
            continue   # les autres GIF sont les mêmes pour la démo
        work = works["demo"] if (variant == "demo" and spec["plan"] in DEMO_CLIPS) else works["complet"]
        film = Film(work, spec["plan"])
        dur = spec["b"] * BAR
        path = os.path.join(tmp, f"gif-{name}")
        render_shot(film, spec, dur, (1920, 1080), False, path)
        suffix = "-demo" if variant == "demo" else ""
        out = os.path.join(out_dir, "gif", f"{name}{suffix}-{lang}.gif")
        ff("-i", path + ".mp4", "-vf",
           "fps=12,scale=616:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=96:stats_mode=diff[p];"
           "[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle", "-loop", "0", out)
        print(f"MONTAGE {out} ({os.path.getsize(out) // 1024} Ko)")


def main():
    work, work_demo, track_path, out_dir, lang = sys.argv[1:6]
    only = None
    for a in sys.argv[6:]:
        if a.startswith("--only="):
            only = a.split("=", 1)[1].split(",")
    os.makedirs(out_dir, exist_ok=True)
    works = {"complet": work, "demo": work_demo}
    track, sr = read_wav(track_path)
    tmp = os.path.join(work, f"montage-{lang}")
    os.makedirs(tmp, exist_ok=True)
    for version in VERSIONS:
        if only and version not in only and "tout" not in only:
            continue
        build(version, lang, works, track, sr, out_dir, tmp)
        if version in VERTICAL:
            build(version, lang, works, track, sr, out_dir, tmp, vertical=True)
    if not only or "gif" in only or "tout" in only:
        gifs(lang, works, out_dir, tmp, "complet")
        gifs(lang, works, out_dir, tmp, "demo")


if __name__ == "__main__":
    main()
