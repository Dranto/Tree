"""Lecteur MIDI minimal (notes seulement), assez pour rendre un thème en numpy (musiques-descente.py).

Tolère l'en-tête sans longueur d'ancien-theme.mid (« MThd » suivi directement de format, pistes, division).
parse(chemin) -> (ppq, [(nom de piste, [(tick, "on" | "off", hauteur, vélocité), …]), …])
"""
import re
import struct


def parse(path):
    d = open(path, "rb").read()
    std = struct.unpack(">I", d[4:8])[0] == 6
    base = 8 if std else 4
    ppq = struct.unpack(">H", d[base + 4: base + 6])[0]
    tracks = []
    for m in re.finditer(b"MTrk", d):
        i = m.start()
        ln = struct.unpack(">I", d[i + 4: i + 8])[0]
        body = d[i + 8: i + 8 + ln]
        j = t = run = 0
        name, ev = "", []

        def vlq(j):
            v = 0
            while True:
                b = body[j]
                j += 1
                v = (v << 7) | (b & 127)
                if not b & 128:
                    return v, j

        while j < len(body):
            dt, j = vlq(j)
            t += dt
            b = body[j]
            if b == 0xFF:
                ty, n = body[j + 1], body[j + 2]
                if ty == 3:
                    name = body[j + 3: j + 3 + n].decode("latin1")
                j += 3 + n
                continue
            if b & 128:
                run = b
                j += 1
            kind = run & 0xF0
            if kind in (0xC0, 0xD0):
                j += 1
                continue
            a, c = body[j], body[j + 1]
            j += 2
            if kind == 0x90 and c > 0:
                ev.append((t, "on", a, c))
            elif kind in (0x80, 0x90):
                ev.append((t, "off", a, 0))
        tracks.append((name, ev))
    return ppq, tracks
