// Runs the Deno tests and tools under plain Node (24+, which strips TypeScript types itself),
// for PCs without Deno. Use it through run.mjs, or directly:
//   node --import ./supabase/functions/_tests/node/register.mjs <file.ts>
// It supplies the few Deno.* calls the tests use and stands in for the two remote imports.
import { registerHooks } from "node:module";
import { readFile, writeFile } from "node:fs/promises";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import nodeTest from "node:test";

const SHIM = {
  "jsr:@std/assert@1": new URL("./assert.mjs", import.meta.url).href,
  "npm:@supabase/supabase-js@2": new URL("./supabase_stub.mjs", import.meta.url).href,
};
registerHooks({
  // Node only strips types; http.ts's HttpError uses constructor parameter properties, so spell those out
  load(url, ctx, next) {
    if (!url.endsWith("/_shared/http.ts")) return next(url, ctx);
    const src = readFileSync(fileURLToPath(url), "utf8").replace(/constructor\(readonly status[^)]*\) \{\s*super\(message \?\? code\);/,
      "status; code; extra; constructor(status, code, message, extra = {}) { super(message ?? code); this.status = status; this.code = code; this.extra = extra;");
    return { format: "module-typescript", source: src, shortCircuit: true };
  },
  resolve(spec, ctx, next) {
    return SHIM[spec] ? { url: SHIM[spec], shortCircuit: true } : next(spec, ctx);
  },
});

globalThis.Deno ??= {
  env: { get: (k) => process.env[k] },
  args: process.argv.slice(2),
  exit: (c) => process.exit(c),
  readTextFile: async (p) => (await readFile(p, "utf8")).replaceAll("\r\n", "\n"), // git checks out CRLF on Windows
  writeTextFile: (p, s) => writeFile(p, s),
  serve() { throw new Error("Deno.serve is not available in the test shim"); },
  test(a, b) {
    if (typeof a === "string") nodeTest(a, b);
    else if (typeof a === "function") nodeTest(a.name, a);
    else (a.ignore ? nodeTest.skip : nodeTest)(a.name, a.fn);
  },
};
