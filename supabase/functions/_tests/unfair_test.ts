// The SQL that repairs finished tests (supabase/checks/iq_rescore_2026_12_21.sql) must hold the same
// lists as unfair.ts. The SQL itself was run against a real Postgres (PGlite) on made-up tests, and
// its scores matched scoreIQ (docs/claude/voodoo-iq.md).
// deno-lint-ignore-file no-explicit-any
import { assert, assertEquals } from "jsr:@std/assert@1";
import { ALSO_RIGHT, ANIMAL_GROUPS, ODD_UNFAIR } from "../_shared/unfair.ts";
import { STANDOUT } from "../_shared/gens/bank_more.ts";
import { ANA } from "../_shared/gens/data.ts";

Deno.test("the score repair SQL holds every unfair word, sentence and odd-one-out set", async () => {
  const sql = await Deno.readTextFile(new URL("../../checks/iq_rescore_2026_12_21.sql", import.meta.url));
  const also = JSON.parse(sql.split("$j$")[1]);
  // only the words that were asked before the fix can be in an old test
  const old = new Set(Object.values(ANA as any).flatMap((x: any) => Object.values(x).flat()));
  assertEquals(also.anagram, Object.fromEntries(Object.entries(ALSO_RIGHT.anagram).filter(([w]) => old.has(w))));
  for (const [s, others] of Object.entries(also.unscramble)) assertEquals(others, ALSO_RIGHT.unscramble[s]);
  for (const t of [...ODD_UNFAIR, ...ANIMAL_GROUPS, ...STANDOUT]) assert(sql.includes(`'${t}'`), t);
});
