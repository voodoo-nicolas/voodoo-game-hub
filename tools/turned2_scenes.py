"""Turned (3D, id turned2): the scenes of the city (docs/turned2/CITY_SCRIPT.md) and of phase 3 (PHASE3_SCRIPT.md),
written short, into scripts/games/turned2/turned2_dialogues.json. The scenes of phase 1 and 2 in that file stay as they are.

    python tools/turned2_scenes.py

A scene is a list of steps, said one after the other:
    L("17A.2", "silver", "journal:x", ..., when=["path:fight"])    a line: number in the script, who says it ("" = a thought), effects
    C(O("17A.10", [steps], effects...), O(...), prompt="")          she chooses; afterwards it goes on with the next step
    B(["path:fight"], [steps], [steps])                             two ways, nobody sees the fork
    D("flag:x", ...)                                                only effects
A line's node is called n<the last number>, so that turned2_act4.gd SHOTS4 can name it ("p3_silver:n5").
"""
import json
import os
import re

PATH = os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))), "scripts", "games", "turned2", "turned2_dialogues.json")


def tid(n):
    return "s" + n.replace(".", "_")


def L(n, who="", *fx, when=None):
    return {"k": "line", "n": n, "who": who, "fx": list(fx), "when": when or []}


def O(n, steps, *fx, when=None):
    return {"n": n, "steps": steps, "fx": list(fx), "when": when or []}


def C(*options, prompt=""):
    return {"k": "choice", "o": options, "prompt": prompt}


def B(when, yes, no=()):
    return {"k": "branch", "when": when, "yes": list(yes), "no": list(no)}


def D(*fx):
    return {"k": "do", "fx": list(fx)}


def build(steps):
    nodes = {}
    count = {"c": 0, "b": 0, "d": 0}

    def name(s):
        if s["k"] == "line":
            return "n" + re.sub(r".*\.", "", s["n"])
        k = s["k"][0]
        count[k] += 1
        return "%s%d" % (k, count[k])

    def run(steps, after):
        """Writes the steps; returns the name of the first one (or `after`)."""
        todo = [(s, name(s)) for s in steps]
        for i, (s, me) in enumerate(todo):
            nxt = todo[i + 1][1] if i + 1 < len(todo) else after
            if me in nodes:
                raise SystemExit("two nodes are called %s" % me)
            n = nodes[me] = {}
            if s["k"] == "line":
                n["speaker"] = s["who"]
                n["text"] = tid(s["n"])
                if s["when"]:
                    n["if"] = s["when"]
                if s["fx"]:
                    n["effects"] = s["fx"]
                if nxt:
                    n["next"] = nxt
            elif s["k"] == "do":
                n["type"] = "do"
                n["effects"] = s["fx"]
                if nxt:
                    n["next"] = nxt
            elif s["k"] == "branch":
                n["type"] = "branch"
                n["if"] = s["when"]
                n["then"] = run(s["yes"], nxt)
                n["else"] = run(s["no"], nxt)
            else:
                n["type"] = "choice"
                n["speaker"] = ""
                if s["prompt"]:
                    n["text"] = tid(s["prompt"])
                n["options"] = []
                for o in s["o"]:
                    q = {"text": tid(o["n"])}
                    if o["when"]:
                        q["if"] = o["when"]
                    if o["fx"]:
                        q["effects"] = o["fx"]
                    to = run(o["steps"], nxt)
                    if to:
                        q["next"] = to
                    n["options"].append(q)
        return todo[0][1] if todo else after

    start = run(steps, "")
    return {"start": start, "nodes": nodes}


FIGHT, EMBRACE, NONE = ["path:fight"], ["path:embrace"], ["!path:fight", "!path:embrace"]
S = {}

# ------------------------------------------------------------------ the city
S["q_letters"] = [L("Q1.1"), L("Q1.2"), L("Q1.3", "", "quest:letters:go", "sfx:page")]
S["q_letter_grinder"] = [L("Q1.4", "grinder", "flag:l_grinder"), L("Q1.5"), L("Q1.6", "grinder"), L("Q1.7", "you"), L("Q1.8", "grinder")]
S["q_letter_flowers"] = [L("Q1.9", "flowers", "flag:l_flowers"), L("Q1.10", "flowers"), L("Q1.11", "you"), L("Q1.12", "flowers")]
S["q_letter_tower"] = [L("Q1.13"), C(
    O("Q1.14", [L("Q1.15", "", "sfx:page"), L("Q1.16", "", "sfx:cloth")], "flag:l_read"),
    O("Q1.17", [L("Q1.18")], "sfx:cloth")), D("flag:l_tower")]
S["q_lamps"] = [L("Q2.1", "lamplighter"), L("Q2.2", "lamplighter", "quest:lamps:go")]
S["q_lamp_quay"] = [L("Q2.5"), L("Q2.6", "bench_man"), C(
    O("Q2.7", [L("Q2.8", "bench_man", "stage:quay_lit"), L("Q2.9", "", "stage:bench_goes")], "flag:lamp_quay"),
    O("Q2.10", [L("Q2.11", "bench_man")], "flag:lamp_left"))]
S["q_lamps_back"] = [B(["flag:lamp_quay"], [L("Q2.12", "lamplighter", "quest:lamps:done")],
                       [L("Q2.13", "lamplighter"), L("Q2.14", "you"), L("Q2.15", "lamplighter", "quest:lamps:done_dark")])]
S["q_duke"] = [L("Q3.1", "boy"), L("Q3.2", "you"), L("Q3.3", "boy", "quest:duke:go")]
S["q_duke_found"] = [L("Q3.4"), B(FIGHT, [L("Q3.6", "", "stage:duke_leans")], [B(EMBRACE, [L("Q3.7", "", "stage:duke_stares"), C(
    O("Q3.8", [L("Q3.9", "", "stage:duke_comes")], "flag:duke_waited"),
    O("Q3.10", [L("Q3.11", "", "stage:duke_comes")], "flag:duke_called"))], [L("Q3.5", "", "stage:duke_comes")])]), D("quest:duke:then")]
S["q_duke_home"] = [L("Q3.12", "boy", "stage:duke_home"), L("Q3.13", "boy"), L("Q3.14", "", "quest:duke:done", "found:flower:daisy")]
S["q_organ"] = [L("Q4.1", "grinder"), L("Q4.2", "you"), L("Q4.3", "grinder", "quest:organ:go")]
S["q_organ_back"] = [L("Q4.7", "grinder"), C(
    O("Q4.8", [L("Q4.9", "grinder", "stage:organ_plays")], "flag:tune_waves"),
    O("Q4.10", [L("Q4.11", "grinder", "stage:organ_plays")], "flag:tune_lullaby")),
    B(FIGHT, [L("Q4.13")], [B(EMBRACE, [L("Q4.14")], [L("Q4.12")])]), D("quest:organ:done")]
S["q_flour"] = [L("Q5.1", "dealer"), L("Q5.2", "dealer"), L("Q5.3", "", "quest:flour:go")]
S["q_flour_boy"] = [L("Q5.4"), L("Q5.5", "thief"), C(
    O("Q5.6", [L("Q5.7", "you", "stage:thief_goes")], "flag:flour_let"),
    O("Q5.8", [L("Q5.9", "you"), D("stage:ring_dealer")], "flag:flour_brought")), D("quest:flour:then"),
    B(["flag:flour_brought"], [L("Q5.18", "dealer"), L("Q5.19", "dealer"), L("Q5.20", "", "quest:flour:done")])]
S["q_flour_dealer"] = [L("Q5.10", "dealer"), C(
    O("Q5.11", [L("Q5.12", "dealer"), L("Q5.13", "dealer")], "flag:flour_rats"),
    O("Q5.14", [L("Q5.15", "dealer"), L("Q5.16", "you"), L("Q5.17", "dealer")], "flag:flour_told")), L("Q5.20", "", "quest:flour:done")]
S["q_flowers_all"] = [L("F.13", "flowers", "flag:flowers_told"), L("F.14", "flowers"), L("F.15", "flowers")]
# the six errands of test 4 (turned2_errands.gd)
S["q_soldiers"] = [L("Q6.1", "toymaker"), L("Q6.2", "you"), L("Q6.3", "toymaker", "quest:soldiers:go")]
S["q_soldiers_back"] = [L("Q6.4", "toymaker", "stage:row"), L("Q6.5", "", "stage:row_falls"), L("Q6.6", "toymaker"), C(
    O("Q6.7", [L("Q6.8", "toymaker")], "flag:kept_drummer"),
    O("Q6.9", [L("Q6.10", "toymaker")], "flag:kept_bent")),
    B(FIGHT, [L("Q6.12")], [B(EMBRACE, [L("Q6.13")], [L("Q6.11")])]), D("quest:soldiers:done")]
S["q_plates"] = [L("Q7.1", "photographer"), L("Q7.2", "you"), L("Q7.3", "photographer"), L("Q7.4", "photographer"), L("Q7.5", "photographer", "quest:plates:go", "stage:takes_camera")]
S["q_plates_back"] = [L("Q7.14", "photographer", "stage:gives_camera"), L("Q7.15", "photographer"), C(
    O("Q7.16", [D("stage:portrait"), B(FIGHT, [L("Q7.18", "photographer")], [B(EMBRACE, [L("Q7.19", "photographer")], [L("Q7.17", "photographer")])])], "flag:portrait"),
    O("Q7.20", [L("Q7.21", "photographer")], "flag:no_portrait")), L("Q7.22", "", "quest:plates:done")]
S["q_stone"] = [L("Q8.1", "mourner"), L("Q8.2", "you"), L("Q8.3", "mourner"), L("Q8.4", "mourner", "quest:stone:go")]
for _s, _n, _no in (("column", "Q8.5", "Q8.12"), ("anchor", "Q8.7", "Q8.13"), ("ship", "Q8.8", "Q8.14")):
    S["q_stone_" + _s] = [L(_n), C(O("Q8.10", [L(_no, "mourner", "stage:widow_comes")]), O("Q8.11", []))]
S["q_stone_hands"] = [L("Q8.9"), C(
    O("Q8.10", [L("Q8.15", "mourner", "stage:widow_comes"), L("Q8.16", "mourner"), B(FIGHT, [L("Q8.18")], [B(EMBRACE, [L("Q8.19")], [L("Q8.17")])]), D("quest:stone:done")]),
    O("Q8.11", []))]
_ready = [L("Q9.8", "", "stage:box_in"), L("Q9.9", "harrow"), C(
    O("Q9.10", [], "flag:said_grey"), O("Q9.11", [L("Q9.12", "harrow", "stage:laugh")]), O("Q9.13", [L("Q9.14", "harrow", "stage:laugh")])),
    L("Q9.15", "lady"), C(
    O("Q9.16", [L("Q9.17", "lady", "stage:laugh")]), O("Q9.18", [], "flag:said_late"), O("Q9.19", [L("Q9.20", "lady", "stage:laugh")])),
    L("Q9.21", "locksmith"), C(
    O("Q9.22", [L("Q9.23", "locksmith", "stage:laugh")]), O("Q9.24", [L("Q9.25", "locksmith", "stage:laugh")]), O("Q9.26", [], "flag:said_asked")),
    B(["flag:said_grey", "flag:said_late", "flag:said_asked"],
      [L("Q9.27", "", "stage:applause"), L("Q9.29", "manager", "stage:box_out"), D("quest:prompter:done")],
      [L("Q9.28", "", "stage:applause"), L("Q9.30", "manager", "stage:box_out"), D("quest:prompter:done_funny")]),
    L("Q9.31", "manager", "found:page:last", "sfx:page")]
_ask = C(O("Q9.5", _ready), O("Q9.6", [L("Q9.7", "manager")]))
S["q_prompter"] = [L("Q9.1", "manager"), L("Q9.2", "you"), L("Q9.3", "manager"), L("Q9.4", "manager", "quest:prompter:go"), _ask]
S["q_prompter_again"] = [L("Q9.3", "manager"), _ask]
S["q_crate"] = [L("Q10.1", "docker"), L("Q10.2", "docker"), L("Q10.3", "you"), L("Q10.4", "docker", "quest:crate:go"), L("Q10.5", when=EMBRACE)]
S["q_crate_ticks"] = [L("Q10.10"), C(
    O("Q10.11", [L("Q10.12", "", "stage:cuckoo")], "flag:crate_opened"),
    O("Q10.13", [L("Q10.14", "docker", "stage:to_docker"), L("Q10.15", "", "stage:cuckoo")], "flag:crate_carried")),
    D("stage:docker_near"), L("Q10.16", "docker"), L("Q10.17", "docker"), L("Q10.18", "you", "quest:crate:done")]
S["q_moths"] = [L("Q11.1", "watchman"), L("Q11.2", "you"), L("Q11.3", "watchman"), L("Q11.4", "watchman", "quest:moths:go")]
S["q_moths_back"] = [L("Q11.5"), L("Q11.6", "you"), L("Q11.7", "watchman"),
    B(FIGHT, [L("Q11.9")], [B(EMBRACE, [L("Q11.10")], [L("Q11.8")])]), D("quest:moths:done")]
S["cab"] = [L("C.2", "cabman"), C(
    O("C.3", [L("C.6", "cabman", "sfx:horse", "hold:1.6", "area:harbor:from_cab")], when=["!flag:at_harbor"]),
    O("C.4", [L("C.6", "cabman", "sfx:horse", "hold:1.6", "area:street:from_cab")], when=["flag:at_harbor"]),
    O("C.5", []))]
# (C.6 stands in both ways: the second one gets a name of its own below)
S["bed"] = [C(
    O("Y.37", [], "hour:20.0", "hold:1.6", "stage:slept", "area:house:bedside", when=["hour<19"]),
    O("Y.38", [], "hour:8.0", "hold:1.6", "stage:slept", "area:house:bedside"),
    O("Y.39", []), prompt="Y.36")]

S["shelter"] = [C(
    O("Y.37", [], "hour:20.0", "hold:1.6", "stage:rested", "area:here:bedside", when=["hour<19"]),
    O("Y.38", [], "hour:8.0", "hold:1.6", "stage:rested", "area:here:bedside"),
    O("Y.39", []), prompt="V.26")]

# ------------------------------------------------------------------ phase 3, FIGHT
S["p3_silver"] = [
    L("17A.2", "silver", "flag:met_silver", "stage:p3_door"), L("17A.3", "you"), L("17A.4", "silver"), L("17A.5", "witness"), L("17A.6", "silver"),
    L("17A.7", "silver"), L("17A.8", "", "stage:p3_hat"), L("17A.9", "silver", "journal:invitation"), C(
        O("17A.10", [L("17A.11", "silver")], "flag:said_died"),
        O("17A.12", [L("17A.13", "silver")], "flag:said_cost")),
    L("17A.14", "", "item:+watch_new", "stage:p3_watch"), L("17A.15", "silver", "journal:new_watch"), L("17A.16", "silver"),
    L("17A.17", "witness", "stage:p3_door_shut", "mission:dose3")]
S["p3_dose"] = [
    L("17A.18", "", "stage:p3_table"), L("17A.19", "witness"), L("17A.20", "you", "drink", "stage:p3_drinks"), L("17A.21", "", "sfx:tick", "stage:p3_press"),
    L("17A.22", "witness", "stage:p3_rest"), L("17A.23", "you"), L("17A.24", "witness", "with:witness", "mission:ask_flower")]
S["p3_flower"] = [L("18A.1", "flowers"), L("18A.2", "flowers"), L("18A.3", "you"), L("18A.4", "flowers"), L("18A.5", "", "mission:first_light")]
S["p3_wait"] = [L("18A.6"), C(
    O("18A.7", [L("18A.9", "witness", "flag:lucia_waited", "hour:6.0", "hold:2.4", "area:street:by_chain")]),
    O("18A.8", []))]
S["p3_dawn"] = [
    L("18A.10", "", "flag:lucia_seen"), L("18A.11", "", "stage:p3_blue"), L("18A.12", "", "dose:lucia", "stage:p3_drops"), L("18A.13", "", "stage:p3_far"),
    L("18A.14", "witness", "journal:lucia", "stage:p3_coat"), L("18A.15", "", "mission:home_sun")]
S["p3_clock"] = [
    L("19A.1", "", "flag:clock_met", "stage:p3_nine"), L("19A.2", "silver"), L("19A.3", "silver"), L("19A.4"), L("19A.5", "witness"), L("19A.6", "silver"),
    L("19A.7", "witness"), L("19A.8", "witness"), L("19A.9", "silver", "journal:bait"), C(
        O("19A.10", [L("19A.11", "you"), L("19A.12", "silver"), L("19A.13")], "flag:bait_no"),
        O("19A.14", [L("19A.15", "you"), L("19A.16"), L("19A.17", "silver")], "flag:bait_maybe")),
    L("19A.18", "", "sfx:bell_far", "with:", "flag:part3_over", "to_be_continued")]

# ------------------------------------------------------------------ phase 3, EMBRACE
S["p3_parasol"] = [
    L("17B.2", "parasol", "flag:asked_fourth", "stage:p3_door"), L("17B.3", "you"), L("17B.4", "parasol"), L("17B.5", "parasol"), L("17B.6", "parasol"),
    L("17B.7", "you"), L("17B.8", "parasol"), L("17B.9", "witness"), L("17B.10", "you", "stage:p3_door_shut", "mission:blood3")]
S["p3_hurt"] = [
    L("18B.1", "hurt", "flag:found_fourth"), L("18B.2", "you"), L("18B.3", "hurt"), L("18B.4", "", "stage:p3_kneel"), L("18B.5", "hurt"), L("18B.6", "hurt"), C(
        O("18B.7", [L("18B.8", "", "stage:p3_pull", "sfx:burn"), L("18B.9", "", "stage:p3_better"), L("18B.10", "hurt"), L("18B.11", "you"),
                    L("18B.12", "hurt", "journal:fourth", "stage:p3_up")], "flag:saved_fourth"),
        O("18B.13", [L("18B.14", "", "stage:p3_push"), L("18B.15", "hurt"), L("18B.16", "", "stage:p3_ash"), L("18B.17", "", "journal:fourth", "stage:p3_up")],
          "flag:ended_fourth")), D("mission:clock3")]
S["p3_accept"] = [
    L("19B.1", "", "flag:clock_met"), L("19B.2", "thin", when=["flag:saved_fourth"]), L("19B.3", "thin", when=["!flag:saved_fourth"]), L("19B.4", "thin", "journal:accepted"),
    L("19B.5", "you"), L("19B.6", "thin"), L("19B.7", "you"), L("19B.8", "thin"), L("19B.9", "thin"), L("19B.10", "thin", "journal:why_me"), L("19B.11", "you"),
    L("19B.12", "thin"), L("19B.13"), C(
        O("19B.14", [L("19B.15", "thin")], "flag:taught_by_him"),
        O("19B.16", [L("19B.17", "", "stage:p3_bows")], "flag:leads_them")),
    L("19B.18", "", "sfx:tick", "stage:p3_clicks"), L("19B.19", "thin", "flag:part3_over", "to_be_continued")]


def main():
    data = json.load(open(PATH, encoding="utf-8"))
    for k, steps in S.items():
        if k == "cab":                                       # the same words in both ways: two nodes
            other = steps[1]["o"][1]
            sc = build([steps[0], C(steps[1]["o"][0], steps[1]["o"][2])])
            o = other["steps"][0]
            sc["nodes"]["n6b"] = {"speaker": o["who"], "text": tid(o["n"]), "effects": o["fx"]}
            sc["nodes"]["c1"]["options"].insert(1, {"text": tid(other["n"]), "if": other["when"], "next": "n6b"})
        else:
            sc = build(steps)
        data[k] = sc
    open(PATH, "w", encoding="utf-8", newline="\n").write(json.dumps(data, indent=2, ensure_ascii=False) + "\n")
    print("%d scenes written, %d in all" % (len(S), len(data)))


if __name__ == "__main__":
    main()
