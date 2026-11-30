"""Bannière officielle « Le Masque » (jalon Vitrine, choisie par Antoine le 30/11) et ses déclinaisons.
L'Esprit masqué en buste, mi-vivant mi-fané, sur un rouge Ronce ; tout est dessiné par le code à partir
du portrait du héros pris dans le jeu (vitrine.tscn, capture « heros_portrait » : avec et sans le héros).
  python3 tools/steam-masque.py PORTRAIT FOND LOGO SORTIE
Sorties : banniere_masque(.png, _sans_titre.png), capsule_principale, capsule_entete, capsule_petite."""
import sys, math, random
from PIL import Image, ImageDraw, ImageFont, ImageFilter, ImageOps, ImageChops, ImageEnhance

PORT, FOND, LOGO, OUT = sys.argv[1:5]
INKR = (52, 8, 10)          # encre de la gravure, rouge très sombre
CREAM = (246, 236, 214)
RED_HI, RED_MID, RED_LO = (206, 66, 50), (150, 34, 32), (62, 12, 14)
GREY = (132, 128, 120)

# ------------------------------------------------------------------ le héros détouré
a = Image.open(PORT).convert('RGB'); b = Image.open(FOND).convert('RGB')
diff = ImageChops.difference(a, b).convert('L')
mask = diff.point(lambda v: 255 if v > 10 else 0).filter(ImageFilter.MaxFilter(3)).filter(ImageFilter.MinFilter(3))
# seule la silhouette du héros (sans ses orbes ni les éclats détachés) : la composante qui touche le masque
_m = mask.copy()
_bb = _m.getbbox()
ImageDraw.floodfill(_m, (_bb[0] + (_bb[2] - _bb[0]) // 2, _bb[1] + (_bb[3] - _bb[1]) // 3), 128)
mask = _m.point(lambda v: 255 if v == 128 else 0)
bb = mask.getbbox()
hero = a.crop(bb); hero.putalpha(mask.crop(bb).filter(ImageFilter.GaussianBlur(0.8)))
hero = hero.crop((0, 0, hero.width, int(hero.height * 0.86)))   # sans l'anneau au sol
# l'orbe posée sur l'épaule (compétence en vol) : effacée au-dessus de l'écharpe
_al = hero.getchannel('A'); _px = _al.load()
for _y in range(318, 392):
    for _x in range(108, 178):
        if ((_x - 142) / 34) ** 2 + ((_y - 354) / 36) ** 2 <= 1 and _y < 400 - 0.4 * (_x - 100) - 5:
            _px[_x, _y] = 0
hero.putalpha(_al)
HW, HH = hero.size


def noise_line(n, seed, amp, freq):
    rnd = random.Random(seed)
    ph = [rnd.uniform(0, 6.28) for _ in range(3)]
    return [amp * (math.sin(i * freq + ph[0]) * 0.6 + math.sin(i * freq * 2.3 + ph[1]) * 0.3 + math.sin(i * freq * 5.1 + ph[2]) * 0.1) for i in range(n)]


def wither(img, cut_x, seed=4):
    """Moitié droite fanée : grise, un peu éteinte ; lisière ondulée soulignée d'encre."""
    w, h = img.size
    rgb = img.convert('RGB')
    g = ImageOps.grayscale(rgb).convert('RGB')
    g = ImageEnhance.Contrast(g).enhance(0.85)
    g = ImageEnhance.Brightness(g).enhance(0.78)
    g = Image.blend(g, Image.new('RGB', (w, h), (118, 110, 100)), 0.35)
    off = noise_line(h, seed, w * 0.035, 0.018)
    m = Image.new('L', (w, h), 0); dm = ImageDraw.Draw(m)
    for y in range(h):
        dm.line([(cut_x + off[y], y), (w, y)], fill=255)
    m = m.filter(ImageFilter.GaussianBlur(2.5))
    out = Image.composite(g, rgb, m)
    # trait d'encre de la lisière, seulement sur le héros
    edge = Image.new('L', (w, h), 0); de = ImageDraw.Draw(edge)
    de.line([(cut_x + off[y] + 3, y) for y in range(h)], fill=200, width=4)
    edge = ImageChops.multiply(edge, img.getchannel('A'))
    out = Image.composite(Image.new('RGB', (w, h), (36, 24, 18)), out, edge)
    # craquelures d'encre sur la moitié fanée
    cr = Image.new('L', (w, h), 0); dc = ImageDraw.Draw(cr)
    rnd = random.Random(seed + 1)
    for _ in range(14):
        x = rnd.uniform(cut_x, w * 0.95); y = rnd.uniform(h * 0.05, h * 0.95); a = rnd.uniform(0, 6.28)
        for _ in range(rnd.randint(4, 9)):
            L = rnd.uniform(6, 16) * w / 600
            nx, ny = x + L * math.cos(a), y + L * math.sin(a)
            dc.line([(x, y), (nx, ny)], fill=170, width=max(1, round(w / 500)))
            if rnd.random() < 0.3:
                b = a + rnd.choice([-1, 1]) * 0.9
                dc.line([(nx, ny), (nx + L * 0.6 * math.cos(b), ny + L * 0.6 * math.sin(b))], fill=140, width=1)
            x, y = nx, ny; a += rnd.uniform(-0.6, 0.6)
    cr = ImageChops.multiply(ImageChops.multiply(cr, m), img.getchannel('A'))
    out = Image.composite(Image.new('RGB', (w, h), (40, 34, 30)), out, cr)
    out.putalpha(img.getchannel('A'))
    return out, off


# ------------------------------------------------------------------ fond
def background(W, H, cx, cy, seed=1):
    rnd = random.Random(seed)
    # dégradé radial chaud derrière la tête
    yy, xx = H, W
    g = Image.new('L', (W, H)); dg = ImageDraw.Draw(g)
    R = math.hypot(max(cx, W - cx), max(cy, H - cy))
    for i in range(80, 0, -1):
        r = R * i / 80
        dg.ellipse((cx - r, cy - r, cx + r, cy + r), fill=int(255 * (1 - i / 80) ** 0.8))
    g = g.filter(ImageFilter.GaussianBlur(30))
    lo = Image.new('RGB', (W, H), RED_LO); mid = Image.new('RGB', (W, H), RED_MID); hi = Image.new('RGB', (W, H), RED_HI)
    im = Image.composite(mid, lo, g.point(lambda v: min(255, v * 2)))
    im = Image.composite(hi, im, g.point(lambda v: max(0, v * 2 - 255)))
    d = ImageDraw.Draw(im, 'RGBA')
    # rayons de gravure fins
    for k in range(120):
        ang = k / 120 * 2 * math.pi + rnd.uniform(-0.004, 0.004)
        r0 = H * 0.30
        d.line([(cx + r0 * math.cos(ang), cy + r0 * math.sin(ang)), (cx + R * 1.2 * math.cos(ang), cy + R * 1.2 * math.sin(ang))],
               fill=INKR + (34 if k % 2 else 18,), width=2 if k % 2 else 1)
    # hachures diagonales dans les coins sombres
    hatch = Image.new('L', (W, H), 0); dh = ImageDraw.Draw(hatch)
    for x in range(-H, W, 9):
        dh.line([(x, H), (x + H, 0)], fill=60, width=1)
    vig = ImageOps.invert(g).point(lambda v: max(0, v - 90) * 255 // 165)
    hatch = ImageChops.multiply(hatch, vig)
    im = Image.composite(Image.new('RGB', (W, H), INKR), im, hatch)
    # grain de papier
    n = Image.effect_noise((W // 2, H // 2), 22).resize((W, H), Image.BICUBIC)
    n = ImageOps.autocontrast(n)
    im = Image.blend(im, ImageChops.multiply(im, ImageOps.colorize(n, (200, 180, 170), (255, 250, 240))), 0.45)
    return im


def bramble(d, x, y, ang, length, width, seed, depth=2, col=INKR + (215,), berries=True):
    """Ronce gravée : tige courbe, épines, quelques feuilles et baies."""
    rnd = random.Random(seed)
    pts = []
    curl = rnd.uniform(-0.006, 0.006)
    a = ang
    for i in range(int(length / 6)):
        pts.append((x, y))
        a += curl + math.sin(i * 0.09 + seed) * 0.02
        x += 6 * math.cos(a); y += 6 * math.sin(a)
    n = len(pts)
    for i in range(n - 1):
        w = max(1, width * (1 - i / n) ** 0.7)
        d.line([pts[i], pts[i + 1]], fill=col, width=round(w))
    for i in range(6, n - 3, rnd.randint(5, 8)):
        (x0, y0), (x1, y1) = pts[i], pts[i + 1]
        ta = math.atan2(y1 - y0, x1 - x0) + (1 if (i // 3) % 2 else -1) * math.pi / 2.6
        w = max(2, width * (1 - i / n))
        L = 6 + w * 2.2
        d.polygon([(x0 - w * 0.5 * math.sin(ta), y0 + w * 0.5 * math.cos(ta)), (x0 + w * 0.5 * math.sin(ta), y0 - w * 0.5 * math.cos(ta)),
                   (x0 + L * math.cos(ta), y0 + L * math.sin(ta))], fill=col)
    if depth > 0:
        for j in range(rnd.randint(1, 2)):
            i = rnd.randint(n // 4, 3 * n // 4)
            (x0, y0), (x1, y1) = pts[i], pts[i + 1]
            ba = math.atan2(y1 - y0, x1 - x0) + rnd.choice([-1, 1]) * rnd.uniform(0.5, 0.9)
            bramble(d, x0, y0, ba, length * rnd.uniform(0.35, 0.55), width * 0.6, seed * 7 + j, depth - 1, col, berries)
    if berries:
        for i in range(n // 3, n, rnd.randint(9, 14)):
            px, py = pts[i]
            for k in range(3):
                bx = px + rnd.uniform(-10, 10); by = py + rnd.uniform(-10, 10); r = rnd.uniform(4, 7)
                d.ellipse((bx - r, by - r, bx + r, by + r), fill=(150, 24, 30, 230), outline=col, width=2)


def specks(d, box, n, seed, kind):
    rnd = random.Random(seed)
    x0, y0, x1, y1 = box
    for _ in range(n):
        x, y = rnd.uniform(x0, x1), rnd.uniform(y0, y1)
        if kind == 'petale':
            r = rnd.uniform(10, 20); a = rnd.uniform(0, math.pi)
            pts = [(x + r * math.cos(a + t) * (1 if i % 2 == 0 else 0.45), y + r * math.sin(a + t) * (1 if i % 2 == 0 else 0.45))
                   for i, t in enumerate([j * math.pi / 2 for j in range(4)])]
            d.polygon(pts, fill=(240, 160, 165, 220), outline=(80, 20, 24, 200))
        elif rnd.random() < 0.35:
            r = rnd.uniform(7, 13); a = rnd.uniform(0, 6.28)
            pts = [(x + r * math.cos(a) * math.cos(t) - r * 0.4 * math.sin(a) * math.sin(t), y + r * math.sin(a) * math.cos(t) + r * 0.4 * math.cos(a) * math.sin(t)) for t in [j * 6.28 / 12 for j in range(12)]]
            d.polygon(pts, fill=(140, 134, 124, 210), outline=(40, 34, 30, 200))
        else:
            r = rnd.uniform(2, 4)
            d.ellipse((x - r, y - r * 0.6, x + r, y + r * 0.6), fill=(150, 146, 138, 150))


def place_logo(im, cx, cy, width, logo):
    lg = logo.resize((width, round(logo.height * width / logo.width)), Image.LANCZOS)
    im.paste(lg, (round(cx - lg.width / 2), round(cy - lg.height / 2)), lg)


def frame(im, inset=22):
    d = ImageDraw.Draw(im, 'RGBA'); w, h = im.size
    d.rectangle((inset, inset, w - inset, h - inset), outline=CREAM + (110,), width=2)
    d.rectangle((inset + 8, inset + 8, w - inset - 8, h - inset - 8), outline=CREAM + (50,), width=1)


logo = Image.open(LOGO).convert('RGBA')
lb = logo.getchannel('A').getbbox(); logo = logo.crop(lb)

def compose(W, H, hero_h, hero_x, hero_top, title=None, brambles=True, frame_on=True, seed=1):
    """hero_x : centre du héros ; hero_top : haut des bois ; title : (cx, cy, largeur) du logo."""
    k = hero_h / HH
    h = hero.resize((round(HW * k), round(HH * k)), Image.LANCZOS)
    h, off = wither(h, int(h.width * 0.53), seed=4)
    x0 = round(hero_x - h.width / 2); y0 = round(hero_top)
    head = (x0 + h.width * 0.54, y0 + h.height * 0.33)
    im = background(W, H, head[0], head[1], seed)
    d = ImageDraw.Draw(im, 'RGBA')
    if brambles:
        s = H / 1080
        bramble(d, -20, H * 0.98, -0.5, 820 * s, 26 * s, 3)
        bramble(d, W * 0.02, H * 1.02, -1.2, 560 * s, 20 * s, 11)
        bramble(d, W + 20, H * 0.02, 2.6, 700 * s, 24 * s, 5)
        bramble(d, W + 10, H * 0.62, 3.0, 460 * s, 18 * s, 17, berries=False)
    # halo crème derrière le héros
    halo = Image.new('L', (W, H), 0)
    halo.paste(h.getchannel('A').filter(ImageFilter.MaxFilter(9)), (x0, y0))
    halo = halo.filter(ImageFilter.GaussianBlur(40 * H / 1080)).point(lambda v: v * 0.55)
    im = Image.composite(Image.new('RGB', (W, H), (255, 214, 170)), im, halo)
    # ombre portée
    sh = Image.new('RGBA', h.size, INKR + (0,)); sh.putalpha(h.getchannel('A').point(lambda v: v * 0.5))
    sh = sh.filter(ImageFilter.GaussianBlur(16 * H / 1080))
    im.paste(sh, (x0 + round(18 * H / 1080), y0 + round(24 * H / 1080)), sh)
    im.paste(h, (x0, y0), h)
    d = ImageDraw.Draw(im, 'RGBA')
    # pétales côté vivant, cendres côté fané
    cut = x0 + h.width * 0.53
    if W >= 900:
        specks(d, (cut - h.width * 0.85, y0 + 80, cut - 40, H), int(22 * W / 1920), 9, 'petale')
    specks(d, (cut + 30, y0, cut + h.width * 0.8, H), int(60 * W / 1920), 10, 'cendre')
    if title:
        place_logo(im, *title, logo)
    if frame_on:
        frame(im, round(22 * H / 1080))
    return im


out = OUT
# Bannière officielle 1920x1080 (et sans titre, pour la presse)
key = compose(1920, 1080, 1260, 1360, 18, title=(510, 520, 820))
key.save(f'{out}/banniere_masque.png')
compose(1920, 1080, 1260, 1360, 18, title=None).save(f'{out}/banniere_masque_sans_titre.png')
# Capsule principale 1232x706, en-tête 920x430, petite 462x174
compose(1232, 706, 880, 880, -30, title=(345, 355, 560)).save(f'{out}/capsule_principale_1232x706.png')
compose(920, 430, 560, 668, -20, title=(270, 220, 440)).save(f'{out}/capsule_entete_920x430.png')
compose(462, 174, 290, 418, -14, title=(170, 92, 310), brambles=False, frame_on=False).save(f'{out}/capsule_petite_462x174.png')
print('ok')
