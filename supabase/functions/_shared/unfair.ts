// Questions that had a second right answer which scored wrong (players, 2026-12-21). A WRONG answer
// to one of them is left out of scoring, whenever it was given; a right one stays, so nobody loses
// points over the fix. What the player chose isn't stored, only right or wrong (`u`).
// The SQL repair of finished tests (supabase/checks/iq_rescore_2026_12_21.sql) holds the same rules;
// _tests/unfair_test.ts fails if its lists fall behind these.
// deno-lint-ignore-file no-explicit-any
import { ANA_ALSO } from "./gens/ana_also.ts";
import { STANDOUT } from "./gens/bank_more.ts";
import { SCRAMBLE } from "./gens/lin2_data.ts";

/** Every other right answer per word / sentence. A stored key that lacks one was unfair. */
export const ALSO_RIGHT: Record<string, Record<string, string[]>> = {
  anagram: { ...ANA_ALSO.en, ...ANA_ALSO.es },
  unscramble: Object.fromEntries([...SCRAMBLE.en, ...SCRAMBLE.es].flat().filter((x) => x[1].length)),
};
/** Odd one out: answers of the sets that had a second odd one: whale (shark isn't a bony fish...),
 *  spider (the ant has no wings), salamander (the snake has no legs), shark (the otter lives on
 *  land too), bamboo (the pine is the only conifer). */
export const ODD_UNFAIR = ["a whale is a mammal", "a spider has 8", "a salamander is", "a shark is a fish", "bamboo is a giant",
  "la ballena es un mam", "la araña tiene 8", "la salamandra es", "el tiburón es un pez", "el bambú es una"];
/** ...and ordinary items whose four animals held one that stands out (snake, whale, penguin...)
 *  against another animal. */
export const ANIMAL_GROUPS = ["mammals", "birds", "fish", "insects", "reptiles", "mamíferos", "aves", "peces", "insectos", "reptiles"];

/** `why` was stored from 2026-10-25. Before that the set is unknown: difficulty 8+ (mostly the
 *  trick sets, five of nine unfair) gets the benefit of the doubt. */
function oddUnfair(key: any, d?: number): boolean {
  if ((key?.key?.rev ?? 1) >= 2) return false;
  const why = key?.why as string | undefined;
  if (!why) return (d ?? 0) >= 8;
  if (ODD_UNFAIR.some((t) => why.includes(t))) return true;
  const m = why.match(/^(.*?) (?:are all|son) .*: ([^:]*)\.$/);
  return !!m && ANIMAL_GROUPS.includes(m[2]) && m[1].split(", ").some((w) => STANDOUT.has(w));
}

export function unfair(gid: string, answerKey: any, d?: number): boolean {
  if (gid === "oddword" || gid === "oddquick") return oddUnfair(answerKey, d);
  const v: string[] = answerKey?.key?.v;
  return !!ALSO_RIGHT[gid] && Array.isArray(v) && (ALSO_RIGHT[gid][v[0]] ?? []).some((x) => !v.includes(x));
}
