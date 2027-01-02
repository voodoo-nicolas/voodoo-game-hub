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
    "W.28": ("things", "garlic"), "W.29": ("missions", "eat_garlic"),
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
# the people of the city (H.40 on): what they say on their way, at work (w_) and at home (h_), and what their houses are called
for _i, _k in enumerate("""
    way_work_0 way_work_1 way_work_2 way_home_0 way_home_1 way_home_2 way_home_late way_church_0 way_church_1 way_bar way_visit pew_0 pew_1 pew_2 queue
""".split()):
    SMALL["H.%d" % (40 + _i)] = ("again", _k)
for _i, _k in enumerate("""
    h_mk_baker w_bakeress h_bakeress w_rentier h_rentier w_hatter h_hatter h_newspaper h_paper_boy w_editor h_editor w_tea h_tea w_bookseller
    h_bookseller h_mk_books h_toymaker h_manager h_vendor w_gardener h_gardener w_shopper h_shopper w_pawnbroker h_pawnbroker w_healer h_healer w_maid
    h_maid w_nanny h_nanny w_tavernkeep h_tavernkeep w_seamstress h_seamstress w_tailor h_tailor w_drinker h_drinker w_clockmaker h_clockmaker
    h_coachman w_lodger h_lodger w_clerk h_clerk w_tearoom h_tearoom h_mourner w_gent h_gent w_governess h_governess w_widow h_widow w_florist
    h_florist w_postman h_postman w_constable h_constable h_grinder h_flowers h_photographer h_lamplighter h_boy h_boy_lost h_reader w_messenger
    h_messenger h_dealer h_cabman h_watchman w_bench_man h_bench_man w_thief h_thief w_gatekeeper h_gatekeeper w_overseer h_overseer w_weaver h_weaver
    w_weaver_b h_weaver_b w_weaver_c h_weaver_c w_founder h_founder h_founder_b w_match_girl h_match_girl h_match_girl_b w_founders_wife
    h_founders_wife w_porter h_porter h_grandmother w_tea_pensioner h_tea_pensioner w_librarian h_librarian w_scholar h_scholar w_chemist h_chemist
    w_assistant h_assistant w_doctor h_doctor w_nurse h_nurse w_nurse_n h_nurse_n w_patient w_patient_b w_walker_out h_walker_out w_walker_wife
    h_walker_wife w_violinist h_violinist w_colonel h_colonel w_student h_student w_devotee h_devotee w_devotee_e w_devotee_b h_devotee_b w_devotee_b_e
    w_devotee_c h_devotee_c h_devotee_d w_parasol h_parasol w_thin h_thin w_grey h_grey w_soldier h_soldier w_silver h_silver h_crate_man w_docker_a
    h_docker_a w_docker_b h_docker_b
""".split()):
    SMALL["H.%d" % (100 + _i)] = ("again", _k)
# the bigger city (V.100 on): the new people, the new places
for _i, _k in enumerate("""w_candlemaker h_candlemaker w_candle_wife h_candle_wife w_bellringer h_bellringer w_choirmaster h_choirmaster w_pilgrim h_pilgrim w_copyist h_copyist
    w_glazier h_glazier w_landlady h_landlady w_embroiderer h_embroiderer w_housekeeper h_housekeeper w_judge h_judge w_piano_teacher h_piano_teacher
    w_gravedigger h_gravedigger w_stonecutter h_stonecutter w_sleepless h_sleepless w_almswoman h_almswoman w_almsman h_almsman w_old_sailor h_old_sailor
    w_knitter h_knitter w_beadle h_beadle w_stationmaster h_stationmaster w_trunkmaker h_trunkmaker w_hotel_porter h_hotel_porter w_traveler h_traveler
    w_lady_suitcase h_lady_suitcase w_salesman h_salesman w_signalman h_signalman w_ticket_clerk h_ticket_clerk w_stoker h_stoker w_stoker_n h_stoker_n
    w_gas_collector h_gas_collector w_navvy h_navvy w_cinder_woman h_cinder_woman w_coalman h_coalman w_laundress h_laundress w_engine_driver
    h_engine_driver w_fortune_teller h_fortune_teller w_wheeltapper h_wheeltapper w_tosher w_tosher_b w_fire_woman w_ratcatcher w_beggar w_beggar_b
    w_flusher w_lost_man w_smuggler w_smuggler_b""".split()):
    SMALL["V.%d" % (100 + _i)] = ("again", _k)
for _i, _k in enumerate("""hill rail sewer crypt shut_house sleeper loft home:hl_s1 home:hl_s2 home:hl_s3 home:hl_s4 home:hl_s5 home:hl_s6 home:hl_s7 home:hl_w1 home:hl_e2
    home:hl_e3 home:hl_e4 home:hl_n1 home:hl_n2 home:hl_n3 home:hl_a1 home:hl_a2 home:hl_a3 home:hl_a4 home:hl_a5 home:hl_a6 home:rl_n1 home:rl_n2
    home:rl_hotel home:rl_n4 home:rl_e1 home:rl_w1 home:rl_w2 home:rl_s1 home:rl_c1 home:rl_c2 home:rl_c3 home:rl_c4 home:rl_c5 home:rl_c6 home:rl_c7
    home:rl_c8""".split()):
    SMALL["V.%d" % (300 + _i)] = ("places", _k)
SMALL["H.439"] = ("again", "way_dead")
SMALL["H.440"] = ("again", "paper_dead")
for _i, _k in enumerate("""
    library institute sanatorium mill hunter_home vampires research devotees works home:st_n2 home:st_n4 home:st_n7 home:st_s1 home:st_s3 home:st_s4
    home:st_s6 home:st_s7 home:sq_n home:sq_w home:sq_s1 home:sq_s3 home:sq_e1 home:sq_e2 home:sq_e3 home:mk_e1 home:mk_e3 home:sh_flour home:ml_h1
    home:ml_h2 home:ml_h3 home:ml_lodge home:ml_t1 home:ml_t2 home:ml_t3 home:ml_t4 home:ml_t5 home:hs_a home:hs_b home:hs_c home:hs_d home:hs_e
    home:hs_f home:hs_f2 home:hs_g home:hb_1
""".split()):
    SMALL["H.%d" % (300 + _i)] = ("places", _k)
FINDS = ("pressed", "cuttings", "pages", "moths", "soldiers")
LABELS = {}                                # number -> what stands before the colon ("Ivy")
WHO = {}                                   # number -> who says it ("Baker's wife", without ", at work")
NAMES = {"list": "The list", "garlic": "Garlic", "aloe": "Aloe leaf", "watch_cloth": "The watch, in its cloth", "watch_new": "The new watch"}
# the list is not crossed out until she has taken the first thing on it: [flag] -> the whole line, before it only the first sentence
LATER = {"list": "list_crossed"}
# ... and what it says further on (not in the script: which lines are still open follows from what the healer gave)
FURTHER = {"list": [("list_five", "The old man's list, folded twice. Only Santa Lucia is still open.")]}
LOOK_AT = {"7.57": "ph_books", "7.58": "ph_herbs", "7.59": "ph_notes", "7.60": "ph_wall", "7.61": "ph_window"}
for _i, _k in enumerate("lib_book lib_stair ins_board ward_card mill_loom hun_map hun_bed vam_names vam_table res_tree res_glass dev_notes dev_altar".split()):
    LOOK_AT["H.%d" % (400 + _i)] = _k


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
        who = re.match(r"\*\*([^*\[,]+)(, at (work|home))?:\*\* ", t)
        if who:
            WHO[n] = who[1]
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


def blocks(src):
    ls = lines()
    known = src[src.index("const SPEAKERS"):src.index("\t# >>> script: names")]      # (who has had a name from the start)
    b = {k: [] for k in ("dialogue", "missions", "journal", "things", "again", "names", "looks", "quests", "errands", "places") + FINDS}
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
    for n, (kind, key) in SMALL.items():       # the city's people have their name from the script as well
        if n in WHO and re.match(r"[wh]_", key):
            who = re.sub(r"_(e|lost)$", "", key[2:])
            if who not in dict(b["names"]) and '"%s":' % who not in known:
                b["names"].append((who, WHO[n]))
    return b


def main():
    src = open(GD, encoding="utf-8").read()
    new = src
    total = 0
    for name, items in blocks(src).items():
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
