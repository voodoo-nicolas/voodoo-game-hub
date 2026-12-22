// Solvers that look for ANOTHER rule behind a sequence question. A sequence is fair only if the
// simplest rules that explain every term shown all lead to the answer in the key. Costs rank how
// simple a rule is; each rule must be confirmed by at least one term beyond those that fix it.

export interface Fit { rule: string; cost: number; next: number }
const near = (a: number, b: number) => Math.abs(a - b) < 1e-9;
const diffs = (x: number[]) => x.slice(1).map((v, i) => v - x[i]);
const same = (x: number[]) => x.length > 0 && x.every((v) => near(v, x[0]));

/** Rules for one plain run of numbers (no interleaving). */
export function plainFits(x: number[]): Fit[] {
  const out: Fit[] = [], n = x.length, last = x[n - 1], D = diffs(x);
  const add = (rule: string, cost: number, next: number) => { if (Number.isFinite(next)) out.push({ rule, cost, next }); };
  if (n >= 3 && same(D)) add(`+${D[0]}`, 1, last + D[0]);
  const ratio = x.slice(1).map((v, i) => v / x[i]);
  if (n >= 3 && x.every((v) => v !== 0) && same(ratio) && !near(ratio[0], 1)) add(`x${ratio[0]}`, 1, last * ratio[0]);
  if (n >= 4 && !same(D)) {
    const DD = diffs(D);
    if (same(DD)) add(`jumps grow by ${DD[0]}`, 2, last + D[n - 2] + DD[0]);
    const dr = D.slice(1).map((v, i) => v / D[i]);
    if (D.every((v) => v !== 0) && same(dr) && Math.abs(dr[0]) > 1 && Number.isInteger(dr[0])) add(`jumps x${dr[0]}`, 2, last + D[n - 2] * dr[0]);
    if (x.slice(2).every((v, i) => near(v, x[i] + x[i + 1]))) add("sum of the last two", 2, last + x[n - 2]);
    // x -> k*x + c
    if (x[1] !== x[0]) {
      const k = (x[2] - x[1]) / (x[1] - x[0]), c = x[1] - k * x[0];
      if (Number.isInteger(k) && Math.abs(k) > 1 && x.slice(1).every((v, i) => near(v, k * x[i] + c))) add(`x${k} ${c}`, 2, k * last + c);
    }
  }
  if (n >= 5) {
    // steps that take turns: +a / +b, +a / xm, xm / +a, xm / xq
    const steps: [string, (p: number, q: number) => number | null, (v: number, s: number) => number][] = [
      ["+", (p, q) => q - p, (v, s) => v + s],
      ["x", (p, q) => (p !== 0 && Number.isInteger(q / p) && Math.abs(q / p) > 1 ? q / p : null), (v, s) => v * s],
    ];
    for (const A of steps) for (const B of steps) {
      const a = A[1](x[0], x[1]), b = B[1](x[1], x[2]);
      if (a === null || b === null || (A[0] === B[0] && near(a, b))) continue;
      if (x.slice(1).every((v, i) => near(v, i % 2 ? B[2](x[i], b) : A[2](x[i], a)))) add(`${A[0]}${a} / ${B[0]}${b}`, 2.5, (n - 1) % 2 ? B[2](last, b) : A[2](last, a));
    }
  }
  if (n >= 4) for (const p of [2, 3]) for (let s = 0; s <= 6; s++) {
    const off = x[0] - s ** p;
    if (x.every((v, i) => near(v, (s + i) ** p + off))) add(`n^${p} ${off}`, 3, (s + n) ** p + off);
  }
  return out;
}

/** Every rule for a sequence, two interleaved runs included. */
export function seqFits(x: number[]): Fit[] {
  const out = plainFits(x);
  if (x.length >= 6) {
    const even = x.filter((_, i) => i % 2 === 0), odd = x.filter((_, i) => i % 2 === 1);
    const E = plainFits(even), O = plainFits(odd), next = x.length % 2 === 0 ? E : O;
    if (E.length && O.length) for (const f of next) out.push({ rule: `two series: ${f.rule}`, cost: 3 + f.cost, next: f.next });
  }
  return out;
}

/** Function machine: simple rules x -> y through every example, and what each gives for `q`. */
export function funcFits(ex: number[][], q: number): Fit[] {
  const out: Fit[] = [];
  const fit = (rule: string, cost: number, f: (x: number) => number) => { if (ex.every(([a, b]) => near(f(a), b))) out.push({ rule, cost, next: f(q) }); };
  const [x0, y0] = ex[0];
  fit(`x + ${y0 - x0}`, 1, (x) => x + y0 - x0);
  if (Number.isInteger(y0 / x0)) fit(`${y0 / x0}x`, 1, (x) => x * y0 / x0);
  for (let a = -6; a <= 12; a++) if (a) fit(`${a}x + c`, 2, (x) => a * x + y0 - a * x0);
  for (let a = 1; a <= 5; a++) fit(`${a}x² + c`, a === 1 ? 2 : 3, (x) => a * x * x + y0 - a * x0 * x0);
  for (let b = -6; b <= 6; b++) if (b) fit(`x² + ${b}x + c`, 3, (x) => x * x + b * x + y0 - x0 * x0 - b * x0);
  for (let c = 1; c <= 3; c++) fit(`x³ + c`, 3, (x) => x ** 3 + y0 - x0 ** 3);
  if (y0 > 0) for (let a = 2; a <= 4; a++) fit(`${a}^x + c`, 3, (x) => a ** x + y0 - a ** x0);
  return out;
}

/** What the simplest rules say comes next (all rules of the lowest cost). */
export function simplest(f: Fit[]): { cost: number; answers: number[]; rules: string[] } {
  const cost = Math.min(...f.map((x) => x.cost)), best = f.filter((x) => x.cost === cost);
  return { cost, answers: [...new Set(best.map((x) => Math.round(x.next * 1e6) / 1e6))], rules: best.map((x) => x.rule) };
}
