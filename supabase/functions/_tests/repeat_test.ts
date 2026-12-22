// Players' report 2026-12-21: in the Spanish language test the same few questions kept coming
// back (A B A C D A), and correct anagrams (CAMION for CAMINO) scored wrong.
// deno-lint-ignore-file no-explicit-any

import { SUBSETS } from "../_shared/gens/lin_rules.ts";
import { STANDOUT, TRICKS_ALL } from "../_shared/gens/bank_more.ts";
import { assert, assertEquals } from "jsr:@std/assert@1";
import { FakeDb } from "./fake_db.ts";
import { GENS, checkAnswer, type Lang } from "../_shared/gens/index.ts";
import { ANA_ALSO } from "../_shared/gens/ana_also.ts";
import { GV, makeFresh, newIqState, nextIqItem, type Resp } from "../_shared/engine.ts";
import { Rng } from "../_shared/rng.ts";
import { scorable } from "../_shared/session.ts";
import sessionStart from "../session-start/handler.ts";

const BANKED = ["anagram", "unscramble", "proverb", "cloze", "synonym", "remote", "inference"];
/** What makes two questions "the same one" to a player. */
function face(it: any): string {
  const d = it.display;
  if (it.gid === "anagram") return it.meta.word;
  if (it.gid === "unscramble") return it.key.v[0];
  return d.saying ?? d.sentence ?? d.word ?? d.passage ?? d.words.slice().sort().join();
}

Deno.test("a bank question comes back only after at least 2 others of its type, and 60 in a row hardly repeat", () => {
  for (const lang of ["en", "es"] as Lang[]) for (const gid of BANKED) for (const d of [2, 5, 9]) for (let s = 0; s < 20; s++) {
    const r = new Rng(s * 7919 + d), used = new Set<string>(), hist: string[] = [];
    for (let i = 0; i < 60; i++) {
      const f = face(makeFresh(gid, d, r, { lang, used, blitz: false }, GV));
      assert(!hist.slice(-2).includes(f), `${gid} ${lang} d${d}: "${f}" came back at once`);
      hist.push(f);
    }
    const size = new Set(hist).size;
    // rule-built questions have no list to run out of: 60 of ONE kind at ONE level (a whole test asks ~10) may hold a few repeats
    assert(size >= 50, `${gid} ${lang} d${d}: only ${size} of 60 differ`);
  }
});

Deno.test("a new test starts with questions the last tests didn't ask", () => {
  for (const lang of ["en", "es"] as Lang[]) for (let s = 0; s < 10; s++) {
    const run = (seen: string[]) => {
      const st = newIqState(s + 1, { gv: GV, seen }), resp: Resp[] = [], faces: string[] = [], p = new Rng(s);
      for (let i = 0; i < 25; i++) {
        const it = nextIqItem("LIN", lang, resp, st);
        if (["anagram", "unscramble", "proverb"].includes(it.gid)) faces.push(it.gid + face(it));
        resp.push({ sec: it.sec, gid: it.gid, d: it.d, a: it.a, b: it.b, c: it.c, u: p.chance(.6) ? 1 : 0, ms: 5000 });
      }
      return { faces, used: st.used };
    };
    const a = run([]), b = run(a.used);
    assertEquals(b.faces.filter((f) => a.faces.includes(f)), [], `${lang} ${s}`);
  }
});

// parity_test.ts stops at the first odd-one-out / analogy / fallacy, so whole tests are checked here
Deno.test("whole tests: never the same kind of question 3x in a row, a mixed test never repeats a section", () => {
  for (let s = 0; s < 12; s++) for (const scope of ["ALL", "LIN", "EXI"]) {
    const st = newIqState(s * 31 + 5, { gv: GV }), resp: Resp[] = [], p = new Rng(s);
    for (let i = 0; i < 50; i++) {
      const it = nextIqItem(scope, s % 2 ? "es" : "en", resp, st);
      resp.push({ sec: it.sec, gid: it.gid, d: it.d, a: it.a, b: it.b, c: it.c, u: p.chance(.6) ? 1 : 0, ms: 5000 });
    }
    for (const sec of new Set(resp.map((x) => x.sec))) {
      const g = resp.filter((x) => x.sec === sec).map((x) => x.gid);
      for (let i = 2; i < g.length; i++) assert(!(g[i] === g[i - 1] && g[i] === g[i - 2]), `${scope}: ${g[i]} 3x in a row`);
    }
    if (scope === "ALL") for (let i = 1; i < resp.length; i++) assert(resp[i].sec !== resp[i - 1].sec, "mixed repeated a section");
  }
});

Deno.test("session-start hands the last tests' questions over, own language only", async () => {
  const db = new FakeDb(), uid = "11111111-1111-4111-8111-111111111111";
  db.tables.profiles = [{ id: uid, age_band: "25-34", minor: false, lang: "es" }];
  const old = (id: string, lang: string, day: number, used: string[], user = uid) => ({ id, user_id: user, mode: "iq", kind: "normal", lang, status: "done", state: { used }, started_at: `2026-12-0${day}T00:00:00Z` });
  db.tables.sessions = [old("a", "es", 1, ["agciudad", "agcamino"]), old("b", "es", 2, ["agciudad", "agbosque"]), old("c", "en", 3, ["agtiger"]), old("d", "es", 4, ["agqueso"], "someone")];
  const out: any = await sessionStart({ body: { mode: "iq", scope: "LIN", dur: 0, lang: "es", gv: GV }, uid, db } as any);
  const s = db.tables.sessions.find((x: any) => x.id === out.session_id)!;
  assertEquals(s.state.seen, ["agcamino", "agciudad", "agbosque"]);
});

Deno.test("scramble: every accepted extra word uses exactly the letters, and scores right", () => {
  const sig = (w: string) => w.split("").sort().join("");
  for (const lang of ["en", "es"]) for (const [w, also] of Object.entries(ANA_ALSO[lang])) for (const x of also) assertEquals(sig(x), sig(w), `${w} / ${x}`);
  const words = new Set<string>();
  for (let s = 0; s < 2000; s++) {
    const it: any = GENS.anagram.make(1 + s % 10, new Rng(s), { lang: "es", used: new Set(), blitz: false });
    words.add(it.meta.word);
    for (const x of ANA_ALSO.es[it.meta.word] ?? []) assert(checkAnswer(it.key, x), x);
  }
  assert(words.size > 800, `only ${words.size} different words in 2,000 questions`);
});

Deno.test("wrong old answers to questions with a second right answer don't count; right ones and the rest do", () => {
  const k = (v: string[]) => ({ key: { t: "any", v } });
  assert(!scorable("anagram", k(["camino"]), 5, 0));
  assert(scorable("anagram", k(["camino"]), 5, 1));
  assert(scorable("anagram", k(["camino", ...ANA_ALSO.es.camino]), 5, 0));
  assert(scorable("anagram", k(["manzana"]), 5, 0));
  assert(!scorable("unscramble", k(["La científica que descubrió la vacuna ganó un premio."]), 9, 0));
  assert(scorable("unscramble", k(["El gato duerme en el sillón."]), 2, 0));
  const o = (why?: string, rev?: number) => ({ key: { t: "idx", v: 1, rev }, why });
  assert(!scorable("oddword", o("The others are reptiles; a salamander is an amphibian."), 9, 0));
  assert(scorable("oddword", o("The others are reptiles; a salamander is an amphibian."), 9, 1));
  assert(scorable("oddword", o("The others are reptiles; a salamander is an amphibian.", 2), 9, 0));
  assert(scorable("oddword", o("The others have four sides; a triangle has three."), 9, 0));
  assert(!scorable("oddword", o("lagarto, serpiente, iguana, caimán son reptiles; oso es de otro grupo: mamíferos."), 4, 0));
  assert(scorable("oddword", o("lagarto, serpiente, iguana, caimán son reptiles; pera es de otro grupo: frutas."), 1, 0));
  assert(scorable("oddword", o("lagarto, camaleón, iguana, caimán son reptiles; oso es de otro grupo: mamíferos."), 4, 0));
  assert(!scorable("oddword", o(), 9, 0) && scorable("oddword", o(), 7, 0));
});

Deno.test("odd one out: no set of four holds an animal that stands out in it; every trick set is five different words", () => {
  for (let s = 0; s < 6000; s++) for (const lang of ["en", "es"] as const) {
    const it: any = GENS.oddword.make(1 + s % 10, new Rng(s), { lang, used: new Set(), blitz: false });
    assert(!it.meta.four.some((w: string) => STANDOUT.has(w)) || TRICKS_ALL.some((t) => t[1] === it.meta.odd || t[3] === it.meta.odd)
      // "four that share something finer" (lin_rules.ts SUBSETS): what they share is the rule, checked in otherOdd()
      || SUBSETS.some((x) => [2, 4].some((i) => it.meta.four.every((w: string) => x[i].split(" ").includes(w)) && x[i + 1].split(" ").includes(it.meta.odd))), it.meta.four.join());
    assert(scorable("oddword", { key: it.key, why: it.why }, it.d, 0));
  }
  for (const t of TRICKS_ALL) assert(new Set([...t[0], t[1]]).size === 5 && new Set([...t[2], t[3]]).size === 5);
});
