#!/usr/bin/env python3
"""Prépare un morceau fait main en couches (écran titre, étages) pour layered_track.gd.

Chaque couche est une piste exportée depuis la mesure 1, toutes au même tempo : l'intro (jouée une fois)
puis la boucle (jouée sans fin). L'outil coupe chaque piste à intro + boucle mesures exactes, replie ce
qui dépasse (la queue de réverb) sur le début de la boucle, pour un raccord sans trou, et écrit
godot/assets/music/hand/<id>/<couche>.ogg et godot/assets/music/hand/<id>.json.

  tools/couches.sh <id> --bpm 84 --intro 4 --boucle 16 socle=socle.wav ronce=ronce.wav …
  tools/couches.sh puits --bpm 80 --intro 0 --boucle 16 socle=… galeries=… nappe=… fond=…

--debut <s> : où commence la mesure 1 dans les fichiers (0 par défaut). --qualite : qualité vorbis (6).
Format du .json : data/README.md › Son (docs/data/son.md).
"""
import argparse
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from boss_track import RATE, decode, encode  # noqa: E402

HAND = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "godot", "assets", "music", "hand")


def prepare(x, start, n_total, loop_start):
    """Coupe à n_total échantillons depuis start ; la queue est repliée sur le début de la boucle."""
    x = x[start:]
    if len(x) < n_total:
        x = np.concatenate([x, np.zeros((n_total - len(x), 2), dtype=np.float32)])
    body = x[:n_total].copy()
    tail = x[n_total:]
    live = np.nonzero(np.max(np.abs(tail), axis=1) > 1e-4)[0] if len(tail) else []
    if len(live):
        tail = tail[: min(live[-1] + 1, n_total - loop_start)]
        body[loop_start:loop_start + len(tail)] += tail
    return body


def main(argv=None):
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("id")
    ap.add_argument("couches", nargs="+", help="nom=fichier audio")
    ap.add_argument("--bpm", type=float, required=True)
    ap.add_argument("--intro", type=int, default=0, help="mesures d'intro (jouées une fois)")
    ap.add_argument("--boucle", type=int, required=True, help="mesures de la boucle")
    ap.add_argument("--temps", type=int, default=4, help="temps par mesure")
    ap.add_argument("--debut", type=float, default=0.0)
    ap.add_argument("--qualite", type=int, default=6)
    ap.add_argument("--source", default="", help="nom du fichier d'origine, noté dans le .json")
    a = ap.parse_args(argv)
    bar = 60.0 / a.bpm * a.temps
    n_total = int(round((a.intro + a.boucle) * bar * RATE))
    loop_start = int(round(a.intro * bar * RATE))
    start = int(round(a.debut * RATE))
    couches = {}
    peak = 0.0
    for item in a.couches:
        name, _, path = item.partition("=")
        if not name or not path:
            sys.exit("couche « %s » : attendu nom=fichier" % item)
        body = prepare(decode(path), start, n_total, loop_start)
        peak = max(peak, float(np.max(np.abs(body))))
        rel = "%s/%s.ogg" % (a.id, name)
        encode(body, os.path.join(HAND, rel), a.qualite)
        couches[name] = rel
        print("%s : %d mesures (%.2f s)" % (rel, a.intro + a.boucle, n_total / RATE))
    data = {"bpm": a.bpm, "bar_beats": a.temps, "intro_mesures": a.intro, "boucle_mesures": a.boucle,
            "source": a.source, "couches": dict(sorted(couches.items()))}
    with open(os.path.join(HAND, a.id + ".json"), "w", encoding="utf-8") as f:
        json.dump(data, f, ensure_ascii=False, indent=2)
        f.write("\n")
    if peak > 1.0:
        print("attention : une couche dépasse 0 dBFS (%.2f) avant mélange" % peak)


if __name__ == "__main__":
    main()
