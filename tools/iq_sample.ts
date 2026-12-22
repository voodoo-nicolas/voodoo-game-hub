// Sample questions as JSON for tools/shot_iq_items.gd:
//   node --no-warnings --import ./supabase/functions/_tests/node/register.mjs tools/iq_sample.ts out.json es setcount,liars [difficulty]
// deno-lint-ignore-file no-explicit-any
import { GV, makeFresh, publicItem } from "../supabase/functions/_shared/engine.ts";
import { type Lang } from "../supabase/functions/_shared/gens/index.ts";
import { Rng } from "../supabase/functions/_shared/rng.ts";
const [out, lang, ids, d] = Deno.args;
const items = ids.split(",").map((gid, i) => {
  const it = makeFresh(gid, Number(d || 6), new Rng(77 + i), { lang: lang as Lang, used: new Set(), blitz: false, gv: GV }, GV)!;
  return { ...publicItem(it, i), key: it.key };
});
await Deno.writeTextFile(out, JSON.stringify({ lang, items } as any));
