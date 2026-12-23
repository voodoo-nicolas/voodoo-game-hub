// The jsr:@std/assert functions the tests use, on node:assert (same strictness).
import nodeAssert from "node:assert/strict";
import { isDeepStrictEqual } from "node:util";

export class AssertionError extends Error {}
export function assert(ok, msg = "assertion failed") { if (!ok) throw new AssertionError(msg); }
export function assertEquals(a, b, msg) {
  if (isDeepStrictEqual(a, b)) return;
  // @std/assert treats { x: undefined } and {} as different, as node does
  try { nodeAssert.deepStrictEqual(a, b); } catch (e) { throw new AssertionError((msg ? msg + "\n" : "") + e.message); }
}
export function assertAlmostEquals(a, b, tol = 1e-7, msg) {
  if (Object.is(a, b) || Math.abs(a - b) <= tol) return;
  throw new AssertionError(msg ?? `${a} is not within ${tol} of ${b}`);
}
function checkError(e, Cls, part, msg) {
  if (Cls && !(e instanceof Cls)) throw new AssertionError(msg ?? `threw ${e?.name}, expected ${Cls.name}`);
  if (part && !String(e?.message).includes(part)) throw new AssertionError(msg ?? `message "${e?.message}" lacks "${part}"`);
  return e;
}
export function assertThrows(fn, Cls, part, msg) {
  let err, threw = false;
  try { fn(); } catch (e) { err = e; threw = true; }
  if (!threw) throw new AssertionError(msg ?? "did not throw");
  return checkError(err, Cls, part, msg);
}
export async function assertRejects(fn, Cls, part, msg) {
  let err, threw = false;
  try { await fn(); } catch (e) { err = e; threw = true; }
  if (!threw) throw new AssertionError(msg ?? "did not reject");
  return checkError(err, Cls, part, msg);
}
