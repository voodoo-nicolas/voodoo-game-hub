"""UX sweep Jan 2027: what every game's options, main buttons, suggestions of other games and RELOADED hits are.

  python tools/hub.py options-scan [id ...]   -> docs/audit/ux_jan2027/{options_tree.md, options_master.csv,
                                                  go_buttons.csv, suggestions.csv, reloaded.csv}
Read-only on the games; it reads the scripts, it does not run them, so a control built in a loop shows once.
"""
import csv
import json
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "docs/audit/ux_jan2027"
KIT = {"home_kit.gd", "menu_styles.gd", "menu_carousel.gd", "landing_styles.gd", "sound_lib.gd", "sprite_lib.gd"}
CONTROL = re.compile(r'(opt_switch|opt_slider|opt_cycle|opt_button|choice_row|section|_opt_toggle|toggle_row|slider_row|neon_button|CheckButton|HSlider)\b')
STRING = re.compile(r'"((?:[^"\\]|\\.)*)"')
MAIN = re.compile(r'"([^"]*\b(?:GO|START|PLAY|QUICK PLAY|RESUME|CONTINUE|PLAY AGAIN|NEXT LEVEL|NEW GAME|TRY AGAIN)\b[^"]*)"', re.I)
OTHER = re.compile(r"_promo\b|promo_card|show_promo|other_games|more_games|try_this|cross_promo|standalone_promo", re.I)


def games(only):
    m = json.loads((ROOT / "manifest.json").read_text(encoding="utf-8"))
    rows = [(i["id"], i["title"], i["category"]) for c in m["categories"] for i in c["games"]]
    return sorted((r for r in rows if not only or r[0] in only), key=lambda r: r[1].lower())


def scripts(gid):
    return [f for f in sorted((ROOT / "scripts/games" / gid).glob("*.gd")) if f.name not in KIT and "i18n" not in f.name]


def functions(text):
    """name -> (first line number, body)"""
    out, name, start, body = {}, None, 0, []
    for n, line in enumerate(text.splitlines(), 1):
        m = re.match(r"\s*(?:static )?func (\w+)", line)
        if m:
            if name:
                out[name] = (start, body)
            name, start, body = m.group(1), n, []
        elif name:
            body.append(line)
    if name:
        out[name] = (start, body)
    return out


def es_table():
    return json.loads((ROOT / "tools/i18n/es.json").read_text(encoding="utf-8"))


def controls(text, func_name):
    funcs, seen, rows = functions(text), set(), []

    def walk(fn):
        if fn in seen or fn not in funcs or len(seen) > 8:
            return
        seen.add(fn)
        start, body = funcs[fn]
        for k, line in enumerate(body, 1):
            code = line.split("#")[0]
            m = CONTROL.search(code)
            if m:
                label = next((s for s in STRING.findall(code[m.end():]) if re.search(r"[A-Za-z]{2}", s)), "")
                rows.append((m.group(1), label, start + k))
            for call in re.findall(r"\b(_\w+)\(", code):
                walk(call)
    walk(func_name)
    return rows


def shared():
    """The kit's own menu: section -> the strings of its controls."""
    text = (ROOT / "tools/templates/home_kit.gd").read_text(encoding="utf-8")
    body = functions(text)["_show_options"][1]
    out = {}
    for line in body:
        m = re.search(r'_opt_section\(body, "\w+", tr\("([^"]+)"\), (\w+)\)', line)
        if m:
            out[m.group(1)] = [(k, lab) for k, lab, _n in controls(text, m.group(2)) if lab]
    return out


def main(only=()):
    OUT.mkdir(parents=True, exist_ok=True)
    es, rows = es_table(), games(only)
    kit = shared()
    tree = ["# Options of every game (python tools/hub.py options-scan)", "",
            "## The shared menu (tools/templates/home_kit.gd `_show_options`), same in every game", ""]
    for sec, items in kit.items():
        tree.append(f"- **{sec}** / {es.get(sec) or sec}")
        tree += [f"  - {lab} / {es.get(lab) or lab} ({kind})" for kind, lab in items]
    tree += ["", "Sections a game has nothing in stay hidden. Below: what each game adds in the last section, named after it.", ""]
    master, go, sug, rel = {}, [], [], []
    for gid, title, cat in rows:
        own = []
        for f in scripts(gid):
            text = f.read_text(encoding="utf-8")
            where = f.relative_to(ROOT).as_posix()
            m = re.search(r'^\s*"options"\s*:\s*(?:Callable\(self, ")?(\w+)', text, re.M)
            if m:
                own += [(k, lab, f"{where}:{n}") for k, lab, n in controls(text, m.group(1))]
            for n, line in enumerate(text.splitlines(), 1):
                code = line.split("#")[0]
                if re.search(r"Button|button|_pill|go\(", code):
                    for lab in MAIN.findall(code):
                        go.append([gid, title, lab, "green (GO)" if re.search(r"\bGO\b", code) else "", f"{where}:{n}"])
                if OTHER.search(code):
                    sug.append([gid, title, code.strip()[:140], f"{where}:{n}"])
        text_all = "\n".join(f.read_text(encoding="utf-8") for f in scripts(gid))
        look = re.search(r'"play_look"\s*:\s*"(\w+)"', text_all)
        colour = re.search(r'"play_color"\s*:\s*Color\("(\w+)"\)', text_all)
        go.append([gid, title, "(shared look)", (look.group(1) if look else "own / automatic") + (" #" + colour.group(1) if colour else ""), "cfg play_look"])
        tree.append(f"## {title} (`{gid}`)")
        tree += [f"- {lab or '(built in code)'} / {es.get(lab) or lab} ({k}) `{w}`" for k, lab, w in own] or ["- only the shared menu"]
        tree.append("")
        for k, lab, w in own:
            if lab:
                master.setdefault(lab.strip(), [k, []])[1].append(gid)
    with open(OUT / "options_master.csv", "w", encoding="utf-8", newline="") as fh:
        w = csv.writer(fh)
        w.writerow(["setting", "section", "type", "from", "games"])
        for sec, items in kit.items():
            for kind, lab in items:
                w.writerow([lab, sec, kind, "shared", "every game that has it"])
        for lab, (kind, ids) in sorted(master.items()):
            w.writerow([lab, "the game's own", kind, "game", " ".join(sorted(set(ids)))])
    for name, head, data in (("go_buttons.csv", ["id", "title", "label", "look", "where"], go),
                             ("suggestions.csv", ["id", "title", "code", "where"], sug)):
        with open(OUT / name, "w", encoding="utf-8", newline="") as fh:
            w = csv.writer(fh)
            w.writerow(head)
            w.writerows(data)
    import subprocess
    hits = subprocess.run(["git", "grep", "-n", "-i", "-I", "reloaded", "--", ".", ":!docs/audit/ux_jan2027", ":!*.svg"],
                          cwd=ROOT, capture_output=True, encoding="utf-8", errors="replace").stdout.splitlines()
    for h in hits:
        path, n, line = h.split(":", 2)
        shown = bool(re.search(r'"[^"]*(RELOADED|Reloaded)[^"]*"', line.split("#")[0])) and path.endswith((".gd", ".json"))
        rel.append([path, n, "text a player may see" if shown else "code, id, file name or note", line.strip()[:160]])
    with open(OUT / "reloaded.csv", "w", encoding="utf-8", newline="") as fh:
        w = csv.writer(fh)
        w.writerow(["file", "line", "kind", "text"])
        w.writerows(rel)
    (OUT / "options_tree.md").write_text("\n".join(tree) + "\n", encoding="utf-8", newline="\n")
    print(f"  {len(rows)} games: {len(master)} settings of their own, {len(go)} main buttons, {len(sug)} suggestion lines, "
          f"{sum(1 for r in rel if r[2].startswith('text'))} RELOADED texts -> {OUT.relative_to(ROOT)}")


if __name__ == "__main__":
    main(set(sys.argv[1:]))
