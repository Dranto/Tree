#!/usr/bin/env python3
"""Index des scripts : une ligne par fichier, pour trouver vite où vit une chose sans ouvrir le code.

Lit l'en-tête de chaque script (le premier commentaire `##` d'un .gd, `#` d'un .sh, la docstring
d'un .py) et écrit docs/index-scripts.md : chemin, nombre de lignes, class_name, extends et la
première phrase de l'en-tête, rangés par dossier. Les longs fichiers (600 lignes et plus) portent leur
taille arrondie, pour lire seulement la partie utile.

    tools/index-scripts.py           réécrit docs/index-scripts.md
    tools/index-scripts.py --check   échoue (code 1) si un script manque, a disparu ou a changé
                                     d'en-tête (CI) ; les tailles arrondies ne comptent pas

Rien à installer : Python 3 seul. L'en-tête d'un nouveau script suffit pour qu'il soit bien décrit.
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
OUT = os.path.join(ROOT, "docs", "index-scripts.md")
MAX_DESC = 170
LONG = 600
SIZE_RE = re.compile(r" \[~\d+ l\.\]")

# (dossier, extensions, récursif)
SOURCES = [
    ("godot/scripts", (".gd",), True),
    ("godot/tests", (".gd",), True),
    ("godot/tools", (".gd",), True),
    ("tools", (".sh", ".py", ".bat"), False),
]


def first_sentence(lines):
    text = " ".join(l.strip() for l in lines if l.strip())
    text = re.sub(r"\s+", " ", text)
    # Coupe à la première fin de phrase, sinon à MAX_DESC.
    m = re.search(r"(?<=[.!?])\s|\s:\s*$", text)
    if m and m.start() <= MAX_DESC:
        text = text[: m.start()].rstrip()
    if len(text) > MAX_DESC:
        text = text[: MAX_DESC - 1].rsplit(" ", 1)[0] + "…"
    return text.replace("|", "\\|")


def header_gd(lines):
    block, started = [], False
    for l in lines[:40]:
        s = l.strip()
        if s.startswith("##"):
            started = True
            t = s[2:].strip()
            if not t:
                break
            block.append(t)
        elif started:
            break
    return block


def header_sh(lines):
    block, started = [], False
    for l in lines[:30]:
        s = l.strip()
        if s.startswith("#!") or s.lower().startswith("@echo") or (not started and not s):
            continue
        if s.startswith("::") or s.lower().startswith("rem "):
            s = "#" + s.split(" ", 1)[1] if " " in s else "#"
        if s.startswith("#"):
            t = s.lstrip("#").strip()
            if not t:
                if started:
                    break
                continue
            started = True
            block.append(t)
        elif started or s:
            break
    return block


def header_py(lines):
    src = "".join(lines[:60])
    m = re.search(r'^(?:#![^\n]*\n)?(?:#[^\n]*\n|\s)*(?:"""|\'\'\')(.*?)(?:"""|\'\'\'|\n\s*\n)', src, re.S)
    if m:
        return [l for l in m.group(1).splitlines()]
    return header_sh(lines)


def describe(path):
    with open(path, encoding="utf-8", errors="replace") as f:
        lines = f.readlines()
    ext = os.path.splitext(path)[1]
    cls = ext_ = ""
    if ext == ".gd":
        block = header_gd(lines)
        for l in lines[:60]:
            if not cls:
                m = re.match(r"\s*class_name\s+(\w+)", l)
                if m:
                    cls = m.group(1)
            if not ext_:
                m = re.match(r"\s*extends\s+([\w.\"/:]+)", l)
                if m:
                    ext_ = m.group(1).strip('"')
                    if ext_.startswith("res://"):
                        ext_ = os.path.basename(ext_)
    elif ext == ".py":
        block = header_py(lines)
    else:
        block = header_sh(lines)
    return len(lines), cls, ext_, first_sentence(block)


def collect():
    sections = []
    for folder, exts, rec in SOURCES:
        base = os.path.join(ROOT, folder)
        groups = {}
        for dirpath, dirnames, filenames in os.walk(base):
            dirnames[:] = sorted(d for d in dirnames if not d.startswith((".", "__")) and d not in ("out", "reference"))
            if not rec and dirpath != base:
                continue
            rel_dir = os.path.relpath(dirpath, ROOT).replace(os.sep, "/")
            for name in sorted(filenames):
                if name.endswith(exts):
                    groups.setdefault(rel_dir, []).append((name, describe(os.path.join(dirpath, name))))
            if not rec:
                dirnames[:] = []
        for rel_dir in sorted(groups):
            sections.append((rel_dir, groups[rel_dir]))
    return sections


def render():
    sections = collect()
    total = sum(len(files) for _, files in sections)
    out = [
        "# Index des scripts",
        "",
        "Généré par `tools/index-scripts.py` (ne pas modifier à la main ; la CI vérifie qu'il est à jour).",
        f"{total} fichiers. Chercher ici d'abord (`grep -i <mot> docs/index-scripts.md`), puis ouvrir",
        "seulement le fichier utile. Colonnes : fichier, [taille si 600 lignes ou plus], `class_name` / `extends`,",
        "première phrase de l'en-tête. Après un script ajouté, renommé ou un en-tête changé : relancer le générateur.",
        "",
    ]
    for rel_dir, files in sections:
        out.append(f"## {rel_dir}/")
        out.append("")
        for name, (n, cls, ext_, desc) in files:
            kind = " ".join(x for x in (f"`{cls}`" if cls else "", f"< {ext_}" if ext_ else "") if x)
            kind = f" {kind}" if kind else ""
            size = f" [~{round(n, -2)} l.]" if n >= LONG else ""
            out.append(f"- `{name}`{size}{kind} : {desc}" if desc else f"- `{name}`{size}{kind}")
        out.append("")
    return "\n".join(out)


def main():
    text = render()
    if "--check" in sys.argv:
        try:
            with open(OUT, encoding="utf-8") as f:
                current = f.read()
        except FileNotFoundError:
            current = ""
        if SIZE_RE.sub("", current) != SIZE_RE.sub("", text):
            print("docs/index-scripts.md n'est pas à jour : lancer tools/index-scripts.py et committer.")
            return 1
        print("docs/index-scripts.md à jour.")
        return 0
    with open(OUT, "w", encoding="utf-8", newline="\n") as f:
        f.write(text)
    print(f"docs/index-scripts.md écrit ({len(text.encode('utf-8')) // 1024} Ko).")
    return 0


if __name__ == "__main__":
    sys.exit(main())
