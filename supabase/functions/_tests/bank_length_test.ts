// Dec-2026 audit: "always pick the longest option" must not beat the hand-written banks. Before
// the audit it scored 85-100 % in HELP, SARCASM, PROVERB, ASSUME and CONTRA; the wrong options were
// rewritten to the same length. Rule: in each tier the right answer is strictly the longest option
// in at most 2 of 5 items (40 %). FEEL / CHANGE answers are mostly single words: not checked.
// deno-lint-ignore-file no-explicit-any

import { assert } from "jsr:@std/assert@1";
import { PROVERB } from "../_shared/gens/lin2_data.ts";
import { ASSUME, CONTRA } from "../_shared/gens/exi2_data.ts";
import { HELP, SARCASM } from "../_shared/gens/int2_data.ts";

const BANKS: [string, any, (x: any) => [string, string[]]][] = [
  ["PROVERB", PROVERB, (x) => [x[1], x[2]]],
  ["ASSUME", ASSUME, (x) => [x[1], x[2]]],
  ["CONTRA", CONTRA, (x) => [x[0], x[1]]],
  ["HELP", HELP, (x) => [x[2], x[3]]],
  ["SARCASM", SARCASM, (x) => [x[2], x[3]]],
];

Deno.test("hand-written banks: the answer is not given away by being the longest option", () => {
  for (const [name, bank, parts] of BANKS) {
    for (const lang of ["en", "es"]) {
      bank[lang].forEach((tier: any[], t: number) => {
        const longest = tier.filter((it) => { const [a, w] = parts(it); return w.every((x) => a.length > x.length); }).length;
        assert(longest <= Math.floor(tier.length * 0.4), `${name} ${lang} tier ${t + 1}: answer is the longest option in ${longest} of ${tier.length}`);
      });
    }
  }
});
