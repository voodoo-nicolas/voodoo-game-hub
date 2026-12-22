// Independent checks of the rule-built critical-thinking and social questions: the text the player
// reads is parsed again and tried against small worlds (assume, contradict), or looked up in the
// tables with the near-miss lists (fallacy, feelings, replies).
// deno-lint-ignore-file no-explicit-any
import type { Item, Lang } from "../../_shared/gens/index.ts";
import { CONTRA_FORMS, DEEDS, FAL_NEAR, FAL_TEXT, GAPS } from "../../_shared/gens/exi_rules.ts";
import { EMO_NEAR, EMO_WORD, FEEL_ROWS, HELP_ROWS, SARC_ROWS, UNKIND } from "../../_shared/gens/int_rules.ts";
import { onlyOne } from "./words.ts";

const fail = (m: string): never => { throw new Error(m); };
const esc = (s: string) => s.replace(/[.*+?^${}()|\\]/g, "\\$&");
/** A template with {N} and [a/b] as a regular expression. */
export const asRe = (t: string) => new RegExp("^" + t.split(/(\[[^\]]+\]|\{[NMKJ]\})/).map((p) => p.startsWith("[") ? "(?:" + p.slice(1, -1).split("/").map((x) => x.split(/(\{[NMKJ]\})/).map((q) => q.startsWith("{") ? "\\p{L}+" : esc(q)).join("")).join("|") + ")" : p.startsWith("{") ? "\\p{L}+" : esc(p)).join("") + "$", "iu");
const groups = (l: Lang) => DEEDS[l].map((x) => x.split("|"));

/** Can the statement be true? Tried in every world of 4 group members and one outsider, or every order of 4 people. */
function possible(text: string, l: Lang): boolean {
  const at = l === "es" ? 2 : 1;
  for (const [G, did, not] of groups(l)) for (const [form, row] of Object.entries(CONTRA_FORMS)) {
    const T = (row[at] as string).replaceAll("{G}", G).replaceAll("{D}", did).replaceAll("{X}", not), m = text.match(new RegExp("^" + esc(T).replace(/\\\{[NMKJ]\\\}/g, "(\\p{L}+)") + "$", "iu"));
    if (!m) continue;
    const names = m.slice(1), ids = [...new Set(names)];
    if (form === "loop" || form === "line") {
      const pairs = [0, 2, 4].map((i) => [names[i], names[i + 1]]);
      const perm = (xs: string[]): string[][] => xs.length < 2 ? [xs] : xs.flatMap((x, i) => perm([...xs.slice(0, i), ...xs.slice(i + 1)]).map((q) => [x, ...q]));
      return perm(ids).some((q) => pairs.every(([a, b]) => q.indexOf(a) < q.indexOf(b)));
    }
    if (ids.length !== names.length) fail(`the same name twice: ${text}`);
    for (let w = 0; w < 32; w++) { // bits 0-3: group members (named ones first), bit 4: the outsider
      const b = (i: number) => !!(w >> i & 1), n = [0, 1, 2, 3].filter(b).length;
      const ok = ({ allBut: n === 4 && !b(0), noneBut: n === 0 && [0, 1, 2, 3].some(b), onlyBoth: n === 1 && b(0) && b(1), count: n === 2 && b(0) && b(1) && b(2), most: n > 2 && !b(0), outside: n === 0 && b(4), onlyNot: n === 1 && b(0) && !b(1), count3: n === 3 && b(0) && b(1) && b(2), split: n >= 1 && n < 4 } as Record<string, boolean>)[form];
      if (ok) return true;
    }
    return false;
  }
  return fail(`can't read: ${text}`);
}

export const LOGIC_CHECKS: Record<string, (it: Item, lang: Lang) => void> = {
  assume(it, l) {
    if (!(it.meta as any).ruled) return;
    const arg = (it.display as any).argument as string, row = GAPS[l].map((x) => x.split("|")).filter((x) => arg.includes(x[1]) && arg.includes(x[3]));
    if (row.length !== 1) fail(`${row.length} rows fit "${arg}"`);
    const [, , A, B] = row[0], neg = /isn't|no es/.test(arg);
    const says = (o: string) => /^(At least one|Hay algún)/.test(o) ? (/isn't|no es/.test(o) ? "somenot" : "some") : new RegExp(`^(Every|Todo) ${esc(A)} (is|es) ${esc(B)}\\.$`).test(o) ? "all" : /^(Every|Todo lo que|Quien)/.test(o) ? "conv" : fail(`can't read ${o}`);
    // a world: which of the four kinds (A or not, B or not) exist; x is one of them
    onlyOne(it, (o) => {
      const s = says(o);
      for (let w = 1; w < 16; w++) {
        const has = (a: number, b: number) => !!(w >> (a * 2 + b) & 1);
        const holds = s === "all" ? !has(1, 0) : s === "conv" ? !has(0, 1) : s === "some" ? has(1, 1) : has(1, 0);
        if (holds && has(1, 0)) return false; // x could be A and not B: the step (either way round) fails
      }
      return true;
    });
    void neg;
  },
  contradict(it, l) { if ((it.meta as any).ruled) onlyOne(it, (o) => !possible(o, l)); },
  fallacy(it, l) {
    const id = (it.meta as any)?.fal; if (!id) return;
    const text = (it.display as any).argument as string, hit = FAL_TEXT.filter((x) => (l === "es" ? x[3] : x[2]).some((t) => asRe(t).test(text))).map((x) => x[0]);
    if (hit.length !== 1) fail(`${hit.length} fallacies have this text: ${text}`);
    onlyOne(it, (o) => o === hit[0] || FAL_NEAR.some((g) => g.includes(o) && g.includes(hit[0])));
  },
  feel(it, l) { feeling(it, l, 0); }, change(it, l) { feeling(it, l, 1); },
  help(it, l) {
    if (!(it.meta as any).ruled) return;
    const good = HELP_ROWS[l].map((x) => x.split("|")).filter((x) => asRe(x[0]).test((it.display as any).story));
    if (good.length !== 1) fail(`${good.length} rows fit`);
    const bad = Object.values(UNKIND[l]).flat().map(asRe);
    onlyOne(it, (o) => { const g = asRe(good[0][1]).test(o), b = bad.some((x) => x.test(o)); if (g === b) fail(`unknown reply: ${o}`); return g; });
  },
  sarcasm(it, l) {
    if (!(it.meta as any).ruled) return;
    const row = SARC_ROWS[l].map((x) => x.split("|")).filter((x) => asRe(x[1]).test((it.display as any).quote));
    if (row.length !== 1) fail(`${row.length} rows fit`);
    onlyOne(it, (o) => asRe(row[0][2]).test(o));
  },
};
function feeling(it: Item, l: Lang, kind: number) {
  if (!(it.meta as any).ruled) return;
  const story = (it.display as any).story as string, body = kind ? story.split(/Then this happens: |Y entonces pasa esto: /)[1] : story;
  const rows = FEEL_ROWS[l].filter((x) => asRe(x[1]).test(body));
  if (rows.length !== 1) fail(`${rows.length} rows fit "${body}"`);
  const e = rows[0][0], of = (w: string) => Object.entries(EMO_WORD).find(([, v]) => v.includes(w))?.[0] ?? fail(`unknown feeling ${w}`);
  onlyOne(it, (o) => of(o) === e || EMO_NEAR.some((g) => g.includes(of(o) as any) && g.includes(e)));
}
