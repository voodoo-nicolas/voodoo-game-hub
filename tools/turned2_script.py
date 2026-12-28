"""Turned (3D, id turned2): puts the owner's approved script into the game.

    python tools/turned2_script.py            writes the words into scripts/games/turned2/turned2_text.gd
    python tools/turned2_script.py --check    only says whether the game's words are the script's

The words live in docs/turned2/PHASE1_SCRIPT.md, PHASE2_, PHASE3_ and CITY_SCRIPT.md (the errands), one numbered line each (`9.6`, `13A.6`, `Q3.4`). In the game the line has the
same number: text id "s9_6". To change a line: change it in the script, run this, put its Spanish into
tools/i18n/es.json, `python tools/hub.py i18n`. The blocks between the >>> and <<< marks belong to this tool.
"""
import os
import re
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DOCS = [os.path.join(ROOT, "docs", "turned2", n + "_SCRIPT.md") for n in ("PHASE1", "PHASE2", "CITY", "PHASE3")]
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
    # phase 3
    "Z.2": ("missions", "knock3"), "Z.3": ("missions", "dose3"), "Z.4": ("missions", "ask_flower"), "Z.5": ("missions", "first_light"),
    "Z.6": ("missions", "home_sun"), "Z.7": ("missions", "clock_nine"), "Z.8": ("missions", "blood3"), "Z.9": ("missions", "water3"),
    "Z.10": ("missions", "clock3"),
    "Z.11": ("journal", "invitation"), "Z.12": ("journal", "new_watch"), "Z.13": ("journal", "lucia"), "Z.14": ("journal", "bait"),
    "Z.15": ("journal", "fourth"), "Z.16": ("journal", "accepted"), "Z.17": ("journal", "why_me"),
    "Z.18": ("things", "watch_new"),
    "Z.19": ("again", "silver"), "Z.20": ("again", "witness_else"), "Z.21": ("again", "witness_night"), "Z.22": ("again", "hurt"),
    "Z.23": ("names", "silver"), "Z.24": ("names", "hurt"),
    # the city: the errands' titles, what the notebook says about them, and what people there say again
    "Y.1": ("quests", "letters"), "Y.2": ("quests", "lamps"), "Y.3": ("quests", "duke"), "Y.4": ("quests", "organ"), "Y.5": ("quests", "flour"),
    "Y.6": ("errands", "letters:go"), "Y.7": ("errands", "letters:done"), "Y.8": ("errands", "lamps:go"), "Y.9": ("errands", "lamps:then"),
    "Y.10": ("errands", "lamps:done"), "Y.11": ("errands", "lamps:done_dark"), "Y.12": ("errands", "duke:go"), "Y.13": ("errands", "duke:then"),
    "Y.14": ("errands", "duke:done"), "Y.15": ("errands", "organ:go"), "Y.16": ("errands", "organ:then"), "Y.17": ("errands", "organ:done"),
    "Y.18": ("errands", "flour:go"), "Y.19": ("errands", "flour:then"), "Y.20": ("errands", "flour:done"),
    "Y.22": ("again", "grinder"), "Y.23": ("again", "flowers"), "Y.24": ("again", "lamplighter_market"), "Y.25": ("again", "boy"),
    "Y.26": ("again", "dealer"), "Y.27": ("again", "mk_baker"), "Y.28": ("again", "mk_books"), "Y.29": ("again", "paper_boy"),
    "Y.30": ("again", "reader"), "Y.33": ("again", "lamplighter_day"), "Y.35": ("again", "bench_man"),
    "Y.42": ("quests", "soldiers"), "Y.43": ("quests", "plates"), "Y.44": ("quests", "stone"), "Y.45": ("quests", "prompter"), "Y.46": ("quests", "crate"),
    "Y.47": ("quests", "moths"), "Y.48": ("errands", "soldiers:go"), "Y.49": ("errands", "soldiers:then"), "Y.50": ("errands", "soldiers:done"),
    "Y.51": ("errands", "plates:go"), "Y.52": ("errands", "plates:then"), "Y.53": ("errands", "plates:done"), "Y.54": ("errands", "stone:go"),
    "Y.55": ("errands", "stone:done"), "Y.56": ("errands", "prompter:go"), "Y.57": ("errands", "prompter:done"), "Y.58": ("errands", "prompter:done_funny"),
    "Y.59": ("errands", "crate:go"), "Y.60": ("errands", "crate:done"), "Y.61": ("errands", "moths:go"), "Y.62": ("errands", "moths:then"),
    "Y.63": ("errands", "moths:done"), "Y.64": ("again", "toymaker"), "Y.65": ("again", "photographer"), "Y.66": ("again", "mourner"),
    "Y.67": ("again", "manager"), "Y.68": ("again", "docker"), "Y.69": ("again", "watchman"),
}
FLOWERS = ["ivy", "rosemary", "pansy", "violet", "forget", "lavender", "foxglove", "snowdrop", "daisy", "marigold", "chrysanthemum", "poppy"]
CUTTINGS = ["hand", "wireless", "airship", "paris", "pavement", "camera", "radium", "electric"]
PAGES = ["stair", "candle", "answer", "household", "portrait", "steps", "locksmith", "thirtieth", "door", "last"]
MOTHS = ["hawk", "peppered", "tiger", "swallow", "brass", "clothes", "silver_y", "old_lady"]
SOLDIERS = ["sentry", "deserter", "bather", "scholar", "mountaineer", "quartermaster", "believer", "gardener", "sailor"]
for _i, _f in enumerate(FLOWERS):
    SMALL["F.%d" % (_i + 1)] = ("pressed", _f)
for _i, _f in enumerate(CUTTINGS):
    SMALL["N.%d" % (_i + 1)] = ("cuttings", _f)
for _l, _k, _all in (("P", "pages", PAGES), ("M", "moths", MOTHS), ("S", "soldiers", SOLDIERS)):
    for _i, _f in enumerate(_all):
        SMALL["%s.%d" % (_l, _i + 1)] = (_k, _f)
FINDS = ("pressed", "cuttings", "pages", "moths", "soldiers")
LABELS = {}                                # number -> what stands before the colon ("Ivy")
NAMES = {"list": "The list", "aloe": "Aloe leaf", "watch_cloth": "The watch, in its cloth", "watch_new": "The new watch"}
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
        lab = re.match(r"\*([^*]+):\* ", t)
        if lab:
            LABELS[n] = lab[1]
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
    if kind in FINDS:
        return "\t%s: {\"name\": %s, \"text\": %s},\n" % (gd(key), gd(LABELS[next(n for n, q in SMALL.items() if q == (kind, key))]), gd(t))
    return "\t%s: %s,\n" % (gd(key), gd(t))


def blocks():
    ls = lines()
    b = {k: [] for k in ("dialogue", "missions", "journal", "things", "again", "names", "looks", "quests", "errands") + FINDS}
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
