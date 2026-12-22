// Every dictionary word a set of letters spells. English: ENABLE (public domain, ~170,000 words,
// the list Word Hunt ships). Spanish: words_es.txt.gz here (built by tools/iq_words_es.ps1: every
// order of the letters of each asked word, judged by Windows' Spanish spell checker) plus the
// 5-letter LibreOffice list Wordle ships. Spanish is compared as on the tiles: lower case, no
// accents, ñ kept as its own letter.
import { gunzipSync } from "node:zlib";
import { existsSync, readFileSync } from "node:fs";
import type { Lang } from "../../_shared/gens/index.ts";

const ROOT = new URL("../../../../", import.meta.url);
const LISTS: Record<Lang, string[]> = {
  en: ["scripts/games/word_hunt/word_hunt_words.txt.gz"],
  es: ["scripts/games/wordle/wordle_words_es.txt.gz", "supabase/functions/_tests/validate/words_es.txt.gz"],
};
const sig = (w: string) => [...w].sort().join("");
const maps: Partial<Record<Lang, Map<string, string[]>>> = {};
export const tileForm = (w: string) => w.toLowerCase().normalize("NFD").replace(/n\u0303/g, "ñ").replace(/[\u0300-\u036f]/g, "").normalize("NFC");
function load(lang: Lang) {
  const m = new Map<string, string[]>();
  const seen = new Set<string>();
  for (const f of LISTS[lang]) {
    const url = new URL(f, ROOT);
    if (!existsSync(url)) continue;
    for (const raw of gunzipSync(readFileSync(url)).toString("utf8").split(/\s+/)) {
      const w = tileForm(raw);
      if (w.length < 3 || seen.has(w)) continue;
      seen.add(w);
      const k = sig(w);
      m.set(k, [...(m.get(k) ?? []), w]);
    }
  }
  return { m, size: seen.size };
}
export function isWord(w: string, lang: Lang): boolean { return anagramsOf(tileForm(w), lang).includes(tileForm(w)); }
const sizes: Partial<Record<Lang, number>> = {};
export function anagramsOf(letters: string, lang: Lang): string[] {
  if (!maps[lang]) { const l = load(lang); maps[lang] = l.m; sizes[lang] = l.size; }
  return maps[lang]!.get(sig(letters)) ?? [];
}
export function dictionaryInfo() { anagramsOf("a", "en"); anagramsOf("a", "es"); return `dictionaries: ${sizes.en} English words, ${sizes.es} Spanish`; }
