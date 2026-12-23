// Every generator, at every difficulty 1..10, in both languages, over many seeds:
// the item must have exactly one correct answer. Each check below re-derives
// "correct" independently of the generator's own code (brute force where possible),
// then confirms the stored key accepts that answer and rejects every other option.
//   deno test supabase/functions/_tests/
// deno-lint-ignore-file no-explicit-any

import { assert, assertEquals } from "jsr:@std/assert@1";
import { ANALOGY_WHY } from "../_shared/gens/analogy_why.ts";
import { ANALOGIES } from "../_shared/gens/data.ts";
import { Rng } from "../_shared/rng.ts";
import { GENS, type Lang } from "../_shared/gens/index.ts";
import { CHECKS } from "./gens_checks.ts";
import { NEW10 } from "./validate/new10.ts";

/** Spanish text that puts a masculine article on a feminine symbol (2026-10-27). */
Deno.test("Spanish explanations use the right article for the star and the cross", () => {
  const bad = /(el|un|al) (estrella|cruz)/i;
  for (const gid of ["symsum", "scales", "cubenet"]) for (let d = 1; d <= 10; d++) for (let s = 1; s <= 120; s++) {
    const it = GENS[gid].make(d, new Rng(s), { lang: "es", used: new Set(), blitz: false });
    if (it) assert(!bad.test(it.why ?? ""), `${gid} d${d}: ${it.why}`);
  }
});

const SEEDS = Number(Deno.env.get("GEN_SEEDS") ?? 150);
const LANGS: Lang[] = ["en", "es"];
const ALL_IDS = Object.keys(GENS);

/* ------------ the test ------------ */

Deno.test("there are 102 generators (the prototype's 27 + 10 LOG + 8 SPA + 6 LIN + 6 MUS + 5 NAT + 5 KIN + 5 EXI + 1 SELF + 13 INT + 16 new in gv 10) and each has a uniqueness check", () => {
  assertEquals(ALL_IDS.length, 102);
  for (const id of ALL_IDS) assert(CHECKS[id] ?? NEW10[id], `no check for ${id}`);
});

Deno.test("every analogy has its own explanation, lined up with data.ts ANALOGIES", () => {
  assertEquals(ANALOGY_WHY.length, (ANALOGIES as any[]).length);
  ANALOGY_WHY.forEach(([first, en, es], i) => {
    assertEquals(first, (ANALOGIES as any[])[i][1][0], `analogy ${i}`);
    assert(en.length > 20 && es.length > 20, `analogy ${i}: missing text`);
  });
});

for (const id of ALL_IDS) {
  Deno.test(`${id}: exactly one correct answer at d = 1..10 (${SEEDS} seeds x en/es)`, () => {
    const g = GENS[id];
    for (const lang of LANGS) {
      for (let d = 1; d <= 10; d++) {
        for (let s = 0; s < SEEDS; s++) {
          const seed = (d * 7919 + s * 104729 + (lang === "es" ? 1 : 0)) >>> 0;
          const it = g.make(d, new Rng(seed), { lang, used: new Set(), blitz: false });
          assert(it, `${id} d${d} seed ${seed}: no item`);
          assert(Number.isFinite(it.a) && Number.isFinite(it.b) && it.c >= 0 && it.c <= 1);
          assert(it.d >= 1 && it.d <= 10);
          // practice tests explain every answer (owner, 2026-10-25): a filled-in sentence
          assert(it.why && it.why.trim().length >= 6 && !/undefined|NaN|\$\{|\[object/.test(it.why), `${id} d${d} ${lang} seed ${seed}: bad why ${JSON.stringify(it.why)}`);
          try {
            if (NEW10[id]) NEW10[id](it, lang);
            else (CHECKS[it.gid === "rotation" && id === "topview" ? "rotation" : id])(it);
          } catch (e) {
            throw new Error(`${id} d${d} ${lang} seed ${seed}: ${(e as Error).message}`);
          }
        }
      }
    }
  });
}
