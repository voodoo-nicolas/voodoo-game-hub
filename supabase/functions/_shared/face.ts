// What makes two questions "the same one" to a player: the thing asked, not the order of the
// options. The engine remakes a question whose face was already asked (engine.ts nextIqItem);
// the validator measures pools and repeats with it.
// deno-lint-ignore-file no-explicit-any
import type { Item } from "./gens/registry.ts";

export function faceOf(it: Item): string {
  const d = it.display as any, m = (it.meta ?? {}) as any;
  switch (it.gid) {
    case "anagram": return m.word;
    case "unscramble": return (it.key as any).v[0];
    case "oddword": case "oddquick": return (d.words as string[]).slice().sort().join();
    case "remote": return (d.words as string[]).slice().sort().join();
    case "synonym": return d.word;
    case "analogy": return [d.a, d.b, d.c].join();
    case "cloze": return d.sentence;
    case "proverb": return d.saying;
    case "contradict": return (d.options as string[]).slice().sort().join("|");
    case "natodd": case "natquick": return (d.creatures as any[]).map((x) => x.join("")).sort().join();
  }
  if (typeof d.passage === "string") return d.passage + (d.q ?? "");
  if (typeof d.story === "string") return d.story + (d.quote ?? "") + (d.q ?? "");
  if (Array.isArray(d.story)) return d.story.join(" ") + d.q;
  if (typeof d.argument === "string") return d.argument;
  if (it.gid === "animalq") return d.text + m.ans;
  if (it.gid === "strongest") return d.q + (d.options as string[]).slice().sort().join("|");
  if (typeof d.text === "string" && d.text) return d.text + (d.q ?? "") + JSON.stringify([d.creatures ?? 0, d.start ?? 0, d.dir ?? 0]);
  if (typeof d.saying === "string") return d.saying;
  // the options are part of the question when nothing else is shown (which fraction is bigger?)
  const { options, ...rest } = d;
  return JSON.stringify(Object.keys(rest).length || !Array.isArray(options) ? rest : options.map((o: unknown) => JSON.stringify(o)).sort());
}

/** Short form kept in the session's `used` list (FNV-1a, base 36). */
export function faceKey(it: Item): string {
  let h = 0x811c9dc5;
  for (const c of it.gid + faceOf(it)) h = Math.imul(h ^ c.codePointAt(0)!, 0x01000193) >>> 0;
  return "#" + h.toString(36);
}
