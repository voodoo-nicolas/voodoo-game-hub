"""Builds the scrambled-letters word bank of the IQ Test (id voodoo_iq).

    python tools/iq_words.py candidates   # words worth asking, from the hub's own EN / ES text
    python tools/iq_words.py orders       # Spanish: every order of their letters worth judging
    python tools/iq_words.py build        # writes gens/anagram_words.ts + validate/words_es.txt.gz

Between the steps the Spanish lists go through Windows' Spanish spell checker (iq_words_es.ps1,
see its header): candidates.es.txt -> candidates.es.ok.txt, orders_N.txt -> orders_N.ok.txt.
Work files live in D:/code/worktrees/iq_tmp (or $IQ_TMP). English words are judged by ENABLE
(public domain, the list Word Hunt ships). The bank holds, for each word, EVERY other dictionary
word its letters spell; the server accepts them all. Spanish words are compared as on the tiles:
lower case, no accents, n-tilde kept as its own letter."""
import collections, glob, gzip, io, itertools, json, os, re, sys, unicodedata
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
TMP = Path(os.environ.get("IQ_TMP", "D:/code/worktrees/iq_tmp"))
WORD = r"[A-Za-zÁÉÍÓÚÜÑáéíóúüñ]+"
DET = set("el la los las un una unos unas del al este esta estos estas ese esa esos esas cada tu tus su sus mi mis nuestro nuestra otro otra otros otras ningún ninguna algún alguna muchos muchas dos tres cuatro cinco".split())
# never asked (still accepted as an answer): rude, grim, alcohol, or only half a word
SKIP = {"en": set("dead death kill killer killed murder corpse blood bloody drunk beer wine vodka whiskey rum gin booze sexy nude slave damn hell drug drugs suicide poison bomb weapon butt boobs crap piss idiot stupid devil demon demons knife stab dying dies died coffin poker casino hostage terror nazi kiss breast blow tavern killers corpses murders".split()),
        "es": set("muerto muerta muerte muertos matar mata mato sangre sangriento cerveza vino vodka ron alcohol borracho puta puto culo mierda sexo desnudo esclavo droga suicidio veneno bomba asesino asesinar cadáver tonto idiota estúpido diablo demonio ataúd póker casino pistola fusil spam bocho pata porno negro negra judío taberna whisky apostar apuesta".split())}


def tile(w: str) -> str:
    w = unicodedata.normalize("NFD", w.lower()).replace("n\u0303", "ñ")
    return unicodedata.normalize("NFC", re.sub(r"[\u0300-\u036f]", "", w))


def pairs():
    """(english, spanish) strings of the hub and its games."""
    out = []

    def rec(x, lang):
        if isinstance(x, dict):
            for k, v in x.items():
                rec(v, k if k in ("en", "es") else lang)
        elif isinstance(x, list):
            for v in x:
                rec(v, lang)
        elif isinstance(x, str) and lang:
            out.append((x, "") if lang == "en" else ("", x))
    for k, v in json.loads((ROOT / "tools/i18n/es.json").read_text(encoding="utf-8")).items():
        if isinstance(v, str):
            out.append((k, v))
        elif isinstance(v, dict):
            out += [(a, b) for a, b in v.items() if isinstance(b, str)]
    for f in glob.glob(str(ROOT / "scripts/games/**/*i18n*.gd"), recursive=True):
        out += re.findall(r'"((?:[^"\\]|\\.)*)"\s*:\s*"((?:[^"\\]|\\.)*)"', Path(f).read_text(encoding="utf-8"))
    for f in glob.glob(str(ROOT / "scripts/games/**/*.json"), recursive=True):
        try:
            rec(json.loads(Path(f).read_text(encoding="utf-8")), None)
        except ValueError:
            pass
    return out


def enable() -> set:
    return set(gzip.open(ROOT / "scripts/games/word_hunt/word_hunt_words.txt.gz", "rt").read().split())


def candidates():
    en, es, lower, noun = (collections.Counter() for _ in range(4))
    for a, b in pairs():
        for w in re.findall(WORD, a):
            en[w.lower()] += 1
            lower[w.lower()] += w[0].islower()
        ws = re.findall(WORD, b)
        for w in ws:
            es[w.lower()] += 1
            lower["es " + w.lower()] += w[0].islower()
        for p, q in zip(ws, ws[1:]):
            noun[q.lower()] += p.lower() in DET
    known = enable()

    def base_en(w):  # a plain plural / past / -ing / -ly form of another listed word
        return any(w.endswith(s) and (w[:-len(s)] in en or w[:-len(s)] + "e" in en or (len(w) > len(s) + 2 and w[-len(s) - 1] == w[-len(s) - 2] and w[:-len(s) - 1] in en))
                   for s in ("s", "es", "ed", "d", "ing", "ly", "er", "est") if len(w) > len(s) + 2) and not w.endswith("ss")
    common = {l.split()[0] for l in (ROOT / "tools/word_wheel/words_en.txt").read_text(encoding="utf-8").split("\n") if l.strip() and l[0].isalpha()}
    out_en = [(w, en[w]) for w in set(en) | common if w in known and 4 <= len(w) <= 9 and (en[w] >= 3 and lower[w] or w in common) and w not in SKIP["en"] and not base_en(w)]
    inf = {w for w in es if re.search("[aei]r$", w)}

    def verb_form(w):  # conjugated form of a listed infinitive, or one no noun looks like
        if re.search("(aste|iste|aron|ieron|aban|ían|abas|ías|amos|emos|imos|arán|erán|irán|ará|erá|irá|arás|erás|irás|aría|ería|iría|ando|iendo|arse|erse|irse|arlo|arla|erlo|irlo|ás|éis|áis)$", w) and w not in ("tías", "días", "compás", "atrás"):
            return True
        return any(w == i[:-2] + s for i in inf for s in ("e", "es", "en", "as", "an", "é", "ó", "í", "ió", "aba", "ía") if noun[w] < 4)
    # looked up often enough: test the verb rule only on words that pass the cheap ones
    pool = [w for w in es if 4 <= len(w) <= 9 and lower["es " + w] and w not in SKIP["es"] and (noun[w] or w in inf)]
    pool = [w for w in pool if not ((w.endswith("s") and w[:-1] in es) or (w.endswith("es") and w[:-2] in es))]
    pool = [w for w in pool if not verb_form(w)]
    TMP.mkdir(parents=True, exist_ok=True)
    (TMP / "candidates.en.json").write_text(json.dumps(sorted(out_en, key=lambda x: (-x[1], x[0]))), encoding="utf-8")
    (TMP / "candidates.es.json").write_text(json.dumps(sorted([(w, es[w]) for w in pool], key=lambda x: (-x[1], x[0])), ensure_ascii=False), encoding="utf-8")
    (TMP / "candidates.es.txt").write_text("\n".join(sorted(set(es))), encoding="utf-8")
    print("en", len(out_en), collections.Counter(len(w) for w, _ in out_en), "\nes", len(pool), collections.Counter(len(w) for w in pool))


ACC = {"a": "á", "e": "é", "i": "í", "o": "ó", "u": "ú"}


def orders(parts=2):
    """Every order of each word's letters whose neighbouring letters occur in Spanish, with each
    place an accent could go. (A pair of letters found in no Spanish word can't be in an anagram.)"""
    ok = set((TMP / "candidates.es.ok.txt").read_text(encoding="utf-8").split())
    cand = [w for w, _ in json.loads((TMP / "candidates.es.json").read_text(encoding="utf-8")) if w in ok and len(tile(w)) <= 8]
    eights = [w for w in cand if len(tile(w)) == 8]  # 40,320 orders each: only the most used
    cand = [w for w in cand if len(tile(w)) < 8] + eights[:220]
    (TMP / "es_asked.json").write_text(json.dumps(cand, ensure_ascii=False), encoding="utf-8")
    corpus = {tile(w) for w in ok} | {tile(w) for w in gzip.open(ROOT / "scripts/games/wordle/wordle_words_es.txt.gz", "rt", encoding="utf-8").read().split()}
    two, three = collections.Counter(), set()
    for w in corpus:
        p = f"^{w}$"
        for a, b in zip(p, p[1:]):
            two[a + b] += 1
        three.update(p[i:i + 3] for i in range(len(p) - 2))
    out, sigs = set(), {}
    for w in cand:
        sigs.setdefault("".join(sorted(tile(w))), w)
    for sig in sigs:
        use3 = len(sig) >= 6

        def grow(pre, left):
            if not left:
                if two[pre[-1] + "$"] and (not use3 or pre[-2:] + "$" in three):
                    w = pre[1:]
                    out.add(w)
                    for i, ch in enumerate(w):
                        if ch in ACC:
                            out.add(w[:i] + ACC[ch] + w[i + 1:])
                return
            for ch in sorted(set(left)):
                if two[pre[-1] + ch] and (not use3 or len(pre) < 2 or pre[-2:] + ch in three):
                    grow(pre + ch, left.replace(ch, "", 1))
        grow("^", sig)
    ls = sorted(out)
    for i in range(parts):
        (TMP / f"orders_{i}.txt").write_text("\n".join(ls[i::parts]), encoding="utf-8")
    print(len(cand), "words,", len(sigs), "letter sets,", len(ls), "orders to judge")


def build():
    es_ok = set()
    for f in TMP.glob("orders_*.ok.txt"):
        es_ok |= set(f.read_text(encoding="utf-8").split())
    ok = set((TMP / "candidates.es.ok.txt").read_text(encoding="utf-8").split())
    es_all = {tile(w) for w in es_ok} | {tile(w) for w in ok if 4 <= len(w) <= 9}
    lists = {"en": enable(), "es": es_all | {tile(w) for w in gzip.open(ROOT / "scripts/games/wordle/wordle_words_es.txt.gz", "rt", encoding="utf-8").read().split()}}
    asked = set(json.loads((TMP / "es_asked.json").read_text(encoding="utf-8")))
    # words found by the full letter-order check of 2026-12-21
    also = (ROOT / "supabase/functions/_shared/gens/ana_also.ts").read_text(encoding="utf-8")
    for lang, part in zip(("en", "es"), also.split("  es: {")):
        lists[lang] |= {w for row in re.findall(r"\[(.*?)\]", part) for w in re.findall(r'"(.+?)"', row)}
    lines = []
    for lang in ("en", "es"):
        by = collections.defaultdict(set)
        for w in lists[lang]:
            by["".join(sorted(w))].add(w)
        rows, seen = collections.defaultdict(list), set()
        for w, _c in json.loads((TMP / f"candidates.{lang}.json").read_text(encoding="utf-8")):  # most used first
            if lang == "es" and w not in asked:
                continue
            t = tile(w)
            sig = "".join(sorted(t))
            if sig in seen or len(set(t)) < 3 or len(t) > 8:
                continue
            seen.add(sig)
            also = sorted(by[sig] - {t})
            rows[len(t)].append(w + ("" if not also else "/" + "/".join(also)))
        print(lang, {k: len(v) for k, v in sorted(rows.items())}, "with others:", sum("/" in x for v in rows.values() for x in v))
        lines.append(f"  {lang}: {{\n" + "".join(f'    {n}: "{" ".join(rows[n])}",\n' for n in sorted(rows)) + "  },\n")
    head = ("// GENERATED by tools/iq_words.py: the scrambled-letters words, most used first, by length. word/other/other =\n"
            "// every other dictionary word with the same letters (all are accepted). Never hand-edit; players' memory\n"
            "// uses the word itself as its key, so rebuilding is safe.\n"
            "export const ANAGRAM_WORDS: Record<string, Record<number, string>> = {\n")
    (ROOT / "supabase/functions/_shared/gens/anagram_words.ts").write_text(head + "".join(lines) + "};\n", encoding="utf-8", newline="\n")
    buf = io.BytesIO()
    with gzip.GzipFile(fileobj=buf, mode="wb", mtime=0) as z:
        z.write("\n".join(sorted(es_all)).encode("utf-8"))
    (ROOT / "supabase/functions/_tests/validate/words_es.txt.gz").write_bytes(buf.getvalue())
    print("words_es", len(es_all), len(buf.getvalue()), "bytes")


if __name__ == "__main__":
    {"candidates": candidates, "orders": orders, "build": build}[sys.argv[1]]()
