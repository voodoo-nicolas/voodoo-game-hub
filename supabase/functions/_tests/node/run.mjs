// Runs every server test file in parallel under Node: node supabase/functions/_tests/node/run.mjs [name ...]
import { spawn } from "node:child_process";
import { readdirSync } from "node:fs";
import { availableParallelism } from "node:os";
import { fileURLToPath } from "node:url";

const dir = fileURLToPath(new URL("../", import.meta.url));
const only = process.argv.slice(2);
const files = readdirSync(dir).filter((f) => f.endsWith("_test.ts") && (!only.length || only.some((o) => f.startsWith(o))));
let bad = 0;
const one = (f) => new Promise((done) => {
  const p = spawn(process.execPath, ["--no-warnings", "--import", new URL("./register.mjs", import.meta.url).href, dir + f]);
  let out = "";
  p.stdout.on("data", (x) => out += x); p.stderr.on("data", (x) => out += x);
  p.on("close", (code) => {
    const n = (k) => out.match(new RegExp(`^. ${k} (\\d+)`, "m"))?.[1] ?? "?";
    console.log(`${code ? "FAIL" : "ok  "} ${f}: ${n("pass")} passed, ${n("fail")} failed`);
    if (code) { bad++; console.log(out.slice(0, 6000)); }
    done();
  });
});
const queue = files.slice();
await Promise.all(Array.from({ length: Math.max(2, availableParallelism() - 1) }, async () => { while (queue.length) await one(queue.shift()); }));
console.log(bad ? `${bad} test file(s) failed` : `all ${files.length} test files passed`);
process.exit(bad ? 1 : 0);
