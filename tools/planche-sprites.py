#!/usr/bin/env python3
"""Assemble la planche des sprites de la surface à partir des rendus de godot/tests/planche_sprites/scene.gd
(un PNG par élément + manifeste.json) : une bande par section (héros, Flétris communs, chaque région, la
Flétrissure, l'annexe de la descente), des groupes titrés, chaque élément sur un carton avec son libellé.
  tools/planche-sprites.py <dossier des rendus> <planche.png> [--largeur=6800] [--allegee=planche_allegee.jpg] [--sections=DOSSIER]"""
import json, os, sys
from PIL import Image, ImageDraw, ImageFilter, ImageFont

args = [a for a in sys.argv[1:] if not a.startswith("--")]
opts = dict(a[2:].split("=", 1) for a in sys.argv[1:] if a.startswith("--") and "=" in a)
src, out = args[0], args[1]
W = int(opts.get("largeur", 6800))
FONT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "assets", "fonts", "CormorantGaramond-Herbier.ttf")
f_title, f_sec, f_grp, f_lab = (ImageFont.truetype(FONT, s) for s in (92, 64, 38, 24))
PAPER = (31, 26, 22)
GOLD = (226, 190, 110)
TEXT = (236, 226, 206)
SOFT = (190, 176, 150)
M = 40          # marge extérieure
GAP = 18        # écart entre cartons
PAD = 14        # marge dans un carton
LAB_H = 84      # place du libellé (trois lignes)
MAX_CELL_H = 760  # au-delà, un élément est réduit (signalé dans le libellé)

meta = json.load(open(os.path.join(src, "manifeste.json")))
ORDER = ["heros", "commun", "ronce", "spore", "vent", "seve", "aube", "racine", "finale", "descente"]
GROUP_ORDER = ["Héros selon le build", "Héros en mouvement", "Armes (au coup)", "Projectiles du héros", "Flétris", "Élites", "Flétris en action",
               "Projectiles des Flétris", "Boss", "La Flétrissure", "Formes guéries (Flétris rendus à la vie)", "Faune", "Lieux",
               "Décor (flétri puis ravivé)", "Vraies formes"]


def hexc(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def lighten(c, k):
    return tuple(int(v + (255 - v) * k) for v in c)


def gold_outline(img, col, w=4):
    a = img.split()[3].point(lambda v: 255 if v > 110 else 0)
    grown = a.filter(ImageFilter.MaxFilter(2 * w + 1))
    ring = Image.new("RGBA", img.size, col + (255,))
    base = Image.new("RGBA", img.size, (0, 0, 0, 0))
    base.paste(ring, (0, 0), grown)
    base.alpha_composite(img)
    return base


def wrap(text, font, width, draw):
    words, lines, cur = text.split(), [], ""
    for w in words:
        t = (cur + " " + w).strip()
        if draw.textlength(t, font=font) <= width or not cur:
            cur = t
        else:
            lines.append(cur)
            cur = w
    if cur:
        lines.append(cur)
    return lines[:3]


def group_key(g):
    for i, name in enumerate(GROUP_ORDER):
        if g == name or g.startswith(name):
            return i
    return len(GROUP_ORDER)


scratch = ImageDraw.Draw(Image.new("RGB", (10, 10)))
gold = hexc(meta.get("or", "e2be6e"))
cells_by_section = {}
for e in meta["elements"]:
    img = Image.open(os.path.join(src, e["file"])).convert("RGBA")
    if e.get("outline"):
        img = gold_outline(img, gold)
    label = e["label"]
    if img.height > MAX_CELL_H:
        k = MAX_CELL_H / img.height
        img = img.resize((max(1, int(img.width * k)), MAX_CELL_H), Image.LANCZOS)
        label += f" (réduit ×{k:.2f})"
    cw = max(img.width + 2 * PAD, 190)
    lines = wrap(label, f_lab, cw - 2 * PAD, scratch)
    cw = max(cw, int(max(scratch.textlength(l, font=f_lab) for l in lines)) + 2 * PAD) if len(lines) == 1 else cw
    cells_by_section.setdefault(e["section"], {}).setdefault(e["group"], []).append((img, lines, cw))

# Mise en page : sections → blocs de groupe (titre + cartons en rangées) rangés côte à côte en étagères.
INNER = W - 2 * M - 60
GROUP_TITLE = 56


def group_block(g, cells):
    """Un groupe : ses rangées de cartons, dans la largeur la plus étroite qui suffit (au plus INNER)."""
    total = sum(c[2] + GAP for c in cells) - GAP
    width = min(INNER, max(total, int(scratch.textlength(g, font=f_grp)) + 10))
    rows, row, rw = [], [], 0
    for c in cells:
        if row and rw + c[2] > width:
            rows.append(row)
            row, rw = [], 0
        row.append(c)
        rw += c[2] + GAP
    if row:
        rows.append(row)
    width = max(sum(c[2] + GAP for c in r) - GAP for r in rows)
    width = max(width, int(scratch.textlength(g, font=f_grp)) + 10)
    heights = [max(c[0].height for c in r) + 2 * PAD + LAB_H for r in rows]
    return {"title": g, "rows": list(zip(rows, heights)), "w": width, "h": GROUP_TITLE + sum(h + GAP for h in heights)}


layout = []
y = M + 170
for sec in ORDER:
    groups = cells_by_section.get(sec)
    if not groups:
        continue
    info = meta["sections"][sec]
    sec_top = y
    y += 110
    blocks = [group_block(g, groups[g]) for g in sorted(groups, key=lambda g: (group_key(g), list(groups).index(g)))]
    placed = []
    x, shelf_h = 0, 0
    for bl in blocks:
        if x and x + bl["w"] > INNER:
            y += shelf_h + 24
            x, shelf_h = 0, 0
        placed.append((M + 30 + x, y, bl))
        x += bl["w"] + 60
        shelf_h = max(shelf_h, bl["h"])
    y += shelf_h + 30
    layout.append((sec_top, y, info, placed, sec))
    y += 40
H = y + M

sheet = Image.new("RGB", (W, H), PAPER)
d = ImageDraw.Draw(sheet)
d.text((M, M), "Arborescence : tous les sprites de la surface", font=f_title, fill=GOLD)
d.text((M + 4, M + 120), f"Rendus par les vrais dessins du code (×{meta.get('echelle', 2):g} la taille en jeu, sauf mention « réduit »). "
       "Élites : liseré d'or et collier de leur région, comme en jeu. Décor : flétri à gauche, ravivé à droite.", font=f_lab, fill=SOFT)
for sec_top, sec_bot, info, placed, _sec in layout:
    sol = hexc(info["sol"])
    band = lighten(sol, 0.08)
    card = lighten(sol, 0.22)
    d.rounded_rectangle([M, sec_top, W - M, sec_bot], radius=22, fill=band, outline=GOLD, width=3)
    d.text((M + 30, sec_top + 18), info["titre"], font=f_sec, fill=GOLD)
    for bx, by, bl in placed:
        d.text((bx + 4, by + 4), bl["title"], font=f_grp, fill=TEXT)
        ry = by + GROUP_TITLE
        for cells, rh in bl["rows"]:
            x = bx
            for img, lines, cw in cells:
                d.rounded_rectangle([x, ry, x + cw, ry + rh], radius=12, fill=card)
                ih = rh - LAB_H - 2 * PAD
                px = x + (cw - img.width) // 2
                py = ry + PAD + (ih - img.height)  # posé en bas : les pieds alignés sur la rangée
                sheet.paste(img, (px, py), img)
                for i, l in enumerate(lines):
                    tw = d.textlength(l, font=f_lab)
                    d.text((x + (cw - tw) / 2, ry + rh - LAB_H + 4 + i * 26), l, font=f_lab, fill=TEXT)
                x += cw + GAP
            ry += rh + GAP

sheet.save(out, optimize=True)
print(f"{out} : {W}×{H}, {sum(len(c) for g in cells_by_section.values() for c in g.values())} éléments")
if "allegee" in opts:
    k = min(1.0, 2600 / W)
    small = sheet.resize((int(W * k), int(H * k)), Image.LANCZOS)
    small.save(opts["allegee"], quality=86, optimize=True)
    print(f"{opts['allegee']} : {small.width}×{small.height}")
if "sections" in opts:
    # Une image par section (même rendu, rognée), plus légère à ouvrir.
    os.makedirs(opts["sections"], exist_ok=True)
    for i, (top, bot, info, _p, sec) in enumerate(layout):
        part = sheet.crop((0, top - 20, W, bot + 20))
        part.save(os.path.join(opts["sections"], f"{i + 1:02d}_{sec}.png"), optimize=True)
    print(f"{len(layout)} sections dans {opts['sections']}")
