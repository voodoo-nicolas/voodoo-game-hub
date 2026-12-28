"""Turned (3D, id turned2): puts the owner's approved script into the game.

    python tools/turned2_script.py            writes the words into scripts/games/turned2/turned2_text.gd
    python tools/turned2_script.py --check    only says whether the game's words are the script's

The words live in docs/turned2/PHASE1_SCRIPT.md and PHASE2_SCRIPT.md, one numbered line each (`9.6`, `13A.6`). In the game the line has the
same number: text id "s9_6". To change a line: change it in the script, run this, put its Spanish into
tools/i18n/es.json, `python tools/hub.py i18n`. The blocks between the >>> and <<< marks belong to this tool.
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DOCS = [os.path.join(ROOT, "docs", "turned2", "PHASE%d_SCRIPT.md" % n) for n in (1, 2)]
GD = os.path.join(ROOT, "scripts", "games", "turned2", "turned2_text.gd")

# the "Small words" of the script -> which list of the game, and the id there
SMALL = {
    "W.1": ("missions", "old_man"), "W.2": ("missions", "to_shop"), "W.3": ("missions", "home_list"), "W.4": ("missions", "greenhouse"),
    "W.5": ("missions", "blood"), "W.6": ("missions", "listen"), "W.7": ("missions", "rest_of_list"), "W.8": ("missions", "home_fed"),
    "W.9": ("journal", "old_man"), "W.10": ("journal", "society"), "W.11": ("journal", "dose"), "W.12": ("journal", "list"),
    "W.13": ("journal", "garlic"), "W.14": ("journal", "watch_why"), "W.15": ("journal", "coat_his"), "W.16": ("journal", "hunter"),
    "W.17": ("journal", "hunter_fed"), "W.18": ("journal", "dont_go"),
    "W.19": ("things", "list"), "W.20": ("things", "aloe"), "W.21": ("things", "watch_cloth"),
    "W.22": ("again", "oldman"), "W.23": ("again", "shopkeeper_later"), "W.24": ("again", "witness_later"),
    "W.25": ("names", "oldman"), "W.26": ("names", "wounded"), "W.27": ("names", "hunter"),
    # phase 2
    "X.1": ("missions", "healer"), "X.2": ("missions", "church"), "X.3": ("missions", "tree"), "X.4": ("missions", "name"),
    "X.5": ("missions", "lock_door"), "X.6": ("missions", "home_fed"), "X.7": ("missions", "noon"), "X.8": ("missions", "shade_home"),
    "X.9": ("missions", "knock"), "X.10": ("missions", "bench"),
    "X.11": ("journal", "healer"), "X.12": ("journal", "two_drops"), "X.13": ("journal", "cousins"), "X.14": ("journal", "lilith"),
    "X.15": ("journal", "parasol_woman"), "X.16": ("journal", "noon"), "X.17": ("journal", "the_three"),
    "X.18": ("journal", "stopped"), "X.19": ("journal", "not_stopped"),
    "X.20": ("again", "healer"), "X.21": ("again", "clerk"), "X.22": ("again", "witness_cousin"), "X.23": ("again", "witness_here"),
}
NAMES = {"list": "The list", "aloe": "Aloe leaf", "watch_cloth": "The watch, in its cloth"}
# the list is not crossed out until she has taken the first thing on it: [flag] -> the whole line, before it only the first sentence
LATER = {"list": "list_crossed"}
# ... and what it says further on (not in the script: which lines are still open follows from what the healer gave)
FURTHER = {"list": [("list_five", "The old man's list, folded twice. Santa Lucia is still open, and whatever is over the page.")]}
LOOK_AT = {"7.57": "ph_books", "7.58": "ph_herbs", "7.59": "ph_notes", "7.60": "ph_wall", "7.61": "ph_window"}


def lines():
    """{number: words} of every numbered line."""
    out = {}
    for raw in [q for d in DOCS for q in open(d, encoding="utf-8")]:
        m = re.match(r"\s*- `([\dA-Z.]+)` (.*)$", raw.rstrip())
        if not m:
            continue
        n, t = m[1], m[2].replace(" ★", "").strip()
        for rx in (r"\*\*\[ (.*) \]\*\*$", r"\*\*[^*]+:\*\* (.*)$", r"\*[^*]+:\* (.*)$", r"\*(.*)\*$"):
            q = re.match(rx, t)
            if q:
                t = q[1]
                break
        if n in out:
            sys.exit("two lines are called %s" % n)
        out[n] = t.strip()
    return out


def gd(s):
    return '"' + s.replace("\\", "\\\\").replace('"', '\\"') + '"'


def entry(kind, key, t):
    if kind == "again":
        return "\t%s: {\"all\": %s},\n" % (gd(key), gd(t))
    if kind == "things":
        first = t if key not in LATER else t[:t.index(". ") + 1]
        out = "\t%s: {\n\t\t\"name\": %s,\n\t\t\"desc\": %s,\n" % (gd(key), gd(NAMES[key]), gd(first))
        if key in LATER:
            more = FURTHER.get(key, []) + [(LATER[key], t)]
            out += "\t\t\"variants\": [%s],\n" % ", ".join("[%s, %s]" % (gd(f), gd(s)) for f, s in more)
        return out + "\t},\n"
    return "\t%s: %s,\n" % (gd(key), gd(t))


def blocks():
    ls = lines()
    b = {k: [] for k in ("dialogue", "missions", "journal", "things", "again", "names", "looks")}
    for n, t in ls.items():
        if n in SMALL:
            kind, key = SMALL[n]
            was = dict(b[kind]).get(key)
            if was is None:
                b[kind].append((key, t))
            elif was != t:
                sys.exit("%s says something else than the line that already is %s" % (n, key))
        elif n in LOOK_AT:
            b["looks"].append((LOOK_AT[n], t))
        else:
            b["dialogue"].append(("s" + n.replace(".", "_"), t))
    return b


def main():
    src = open(GD, encoding="utf-8").read()
    new = src
    total = 0
    for name, items in blocks().items():
        rx = re.compile(r"(\t# >>> script: %s\n).*?(\t# <<< script: %s\n)" % (name, name), re.S)
        if not rx.search(new):
            sys.exit("turned2_text.gd has no block '%s'" % name)
        body = "".join(entry(name, k, t) for k, t in items)
        new = rx.sub(lambda m: m[1] + body + m[2], new)
        total += len(items)
    if "--check" in sys.argv:
        print("the game has the script's words" if new == src else "NOT the script's words: run python tools/turned2_script.py")
        sys.exit(0 if new == src else 1)
    open(GD, "w", encoding="utf-8", newline="\n").write(new)
    print("%d lines from the script are in the game" % total)


if __name__ == "__main__":
    main()
