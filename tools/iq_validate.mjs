// Runs tools/iq_validate.ts under Node, its question types shared out over the CPU's cores.
//   node tools/iq_validate.mjs [--n 10000] [--only gid,gid] [--runs 6]
import { spawn } from "node:child_process";
import { availableParallelism } from "node:os";
import { readFileSync } from "node:fs";

const at = (p) => new URL(p, import.meta.url);
const args = process.argv.slice(2);
const val = (k) => { const i = args.indexOf("--" + k); return i < 0 ? null : args[i + 1]; };
const run = (extra) => new Promise((done) => {
  const p = spawn(process.execPath, ["--no-warnings", "--import", at("../supabase/functions/_tests/node/register.mjs").href, at("iq_validate.ts").pathname.replace(/^\/(\w:)/, "$1"), ...extra]);
  let out = "";
  p.stdout.on("data", (x) => out += x); p.stderr.on("data", (x) => out += x);
  p.on("close", (code) => done({ code, out }));
});
let jobs;
if (val("only") || val("json")) jobs = [args];
else {
  // every generator id, dealt out so the slow drawing types don't land together
  const dir = "../supabase/functions/_shared/gens/";
  const ids = ["log", "log2", "spa", "spa2", "lin", "lin2", "mus", "mus2", "nat", "nat2", "kin", "kin2", "int", "int2", "exi", "exi2", "self2", "new10", ...(process.env.IQ_GEN_FILES ?? "").split(",").filter(Boolean)]
    .flatMap((f) => [...readFileSync(at(`${dir}${f}.ts`), "utf8").matchAll(/\bid: "(\w+)", sec:/g)].map((m) => m[1]));
  const k = availableParallelism(), n = val("n") ?? "10000";
  jobs = n === "0" ? [] : Array.from({ length: k * 2 }, (_, i) => ["--n", n, "--only", ids.filter((_, j) => j % (k * 2) === i).join(",")]);
  if (val("runs")) jobs.push(["--n", "0", "--runs", val("runs")]);
}
const res = [], queue = jobs.slice();
await Promise.all(Array.from({ length: availableParallelism() }, async () => { while (queue.length) res.push(await run(queue.shift())); }));
let head = false;
for (const r of res) for (const l of r.out.split("\n")) {
  if (/^(dictionaries|type )/.test(l)) { if (!head) console.log(l); if (l.startsWith("type ")) head = true; continue; }
  if (l.trim() && !/^OK:/.test(l)) console.log(l);
}
const bad = res.some((r) => r.code);
console.log(bad ? "IQ validator: FAILED" : "IQ validator: every question passed");
process.exit(bad ? 1 : 0);
