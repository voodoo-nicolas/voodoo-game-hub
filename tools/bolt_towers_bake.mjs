// Bakes Bolt Towers' levels to games/bolt_towers/levels.json, so a later change here never reshuffles a
// level under a player's saved progress.
//
//   node tools/bolt_towers_bake.mjs                 every level (all in one process)
//   node tools/bolt_towers_bake.mjs --shard 0/2 --out part0.json    half of the blocks (run the two side by side)
//   node tools/bolt_towers_bake.mjs --even part0.json              deals the odd ones out again
//   node tools/bolt_towers_bake.mjs --merge part0.json part1.json   puts the parts together
//   node tools/bolt_towers_bake.mjs --report        prints the difficulty curve of the baked file
//
// Every level: dealt at random, solved by the solver (its answer is the level's "par" and is stored nowhere
// else: tools/test_bolt_towers.gd solves every level again with the game's own engine), then played by a careless
// test player many times. The share of those games it wins is the level's measured difficulty. The free room on
// the plate is what makes a level easy or hard, so the baker picks the room whose measured share is
// closest to the target for that level, and sorts each block of 10 from easy to hard.
//
// Units: one "group" is the five nuts that always move together. A bolt is an array of groups, bottom first.
import fs from 'node:fs'
import path from 'node:path'
import { fileURLToPath } from 'node:url'

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..')
const OUT = path.join(ROOT, 'games/bolt_towers/levels.json')
const GEN = 1
const LEVELS = 500
const BLOCK = 10
const TRAYS = 2

function rng(seed) {
  let a = seed >>> 0
  return () => {
    a = (a + 0x6d2b79f5) >>> 0
    let t = Math.imul(a ^ (a >>> 15), 1 | a)
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}

// ---------- how a level is built, by level number ----------

// [level, plate bolts, colours, groups a bolt holds, share of hidden groups, target share of wins]
const CURVE = [
  [1, 3, 2, 3, 0, 1.0],
  [3, 5, 4, 3, 0, 1.0],
  [6, 7, 5, 4, 0, 0.97],
  [12, 9, 7, 4, 0.1, 0.92],
  [20, 11, 8, 4, 0.25, 0.86],
  [40, 13, 9, 5, 0.35, 0.78],
  [80, 16, 11, 5, 0.42, 0.66],
  [150, 19, 12, 6, 0.48, 0.5],
  [250, 21, 13, 6, 0.52, 0.36],
  [350, 23, 14, 7, 0.55, 0.25],
  [500, 24, 14, 7, 0.6, 0.12],
]

function params(lv) {
  let i = 0
  while (i < CURVE.length - 2 && lv >= CURVE[i + 1][0]) i++
  const a = CURVE[i], b = CURVE[i + 1]
  const t = Math.min(1, Math.max(0, (lv - a[0]) / (b[0] - a[0])))
  const mix = (k) => a[k] + (b[k] - a[k]) * t
  return { bolts: Math.round(mix(1)), colours: Math.round(mix(2)), cap: Math.floor(mix(3) + 1e-6), hide: mix(4), target: mix(5) }
}

// ---------- dealing ----------

function deal(p, room, rand) {
  // `room` groups of free space on the plate; the rest is nuts. Every colour fills whole bolts.
  const full = Math.floor((p.bolts * p.cap - room) / p.cap)
  const free = p.bolts * p.cap - full * p.cap
  const colours = Math.min(p.colours, full)
  const units = []
  for (let k = 0; k < full; k++) {
    const c = k < colours ? k : Math.floor(rand() * colours)
    for (let j = 0; j < p.cap; j++) units.push(c)
  }
  shuffle(units, rand)
  const size = new Array(p.bolts).fill(p.cap)
  let left = free
  if (left >= p.cap && rand() < 0.75) { size[Math.floor(rand() * p.bolts)] = 0; left -= p.cap }
  while (left > 0) {
    const i = Math.floor(rand() * p.bolts)
    if (size[i] > 1) { size[i]--; left-- }
  }
  const bolts = []
  let at = 0
  for (const n of size) { bolts.push(units.slice(at, at + n)); at += n }
  for (const b of bolts) if (b.length >= p.cap && b.every((c) => c === b[0])) return null
  return bolts
}

function shuffle(a, rand) {
  for (let i = a.length - 1; i > 0; i--) {
    const j = Math.floor(rand() * (i + 1))
    ;[a[i], a[j]] = [a[j], a[i]]
  }
}

// Which groups start hidden ("?"): never a bolt's top run; the middle first, like a core you dig into.
function hide(bolts, share, rand) {
  return bolts.map((b) => {
    const h = b.map(() => 0)
    let top = b.length - 1
    while (top > 0 && b[top - 1] === b[b.length - 1]) top--
    for (let i = 0; i < top; i++) if (rand() < share * (i === 0 ? 0.7 : 1.35)) h[i] = 1
    return h
  })
}

// ---------- rules (the same as scripts/games/bolt_towers/bolt_towers_engine.gd) ----------

function run(b) {
  let n = 0
  while (n < b.length && b[b.length - 1 - n] === b[b.length - 1]) n++
  return n
}

// State: s.b = bolts, plate first, then the trays (cap 1); a finished bolt becomes null.
function moves(s, plate, cap) {
  const out = []
  const tops = s.map((b) => (b && b.length ? b[b.length - 1] : -1))
  const runs = s.map((b) => (b ? run(b) : 0))
  const room = new Uint8Array(32) // colour -> 1 when a plate bolt shows it and has space
  for (let j = 0; j < plate; j++) if (tops[j] >= 0 && s[j].length < cap) room[tops[j]] = 1
  let emptyPlate = -1, emptyTray = -1
  for (let i = 0; i < s.length; i++) if (s[i] && !s[i].length) { if (i < plate) { if (emptyPlate < 0) emptyPlate = i } else if (emptyTray < 0) emptyTray = i }
  for (let i = 0; i < s.length; i++) {
    const a = s[i]
    if (!a || !a.length) continue
    const n = runs[i], c = tops[i], fromTray = i >= plate, mono = n === a.length
    const under = mono ? -1 : a[a.length - 1 - n]
    const opens = mono ? 0 : room[under]
    for (let j = 0; j < plate; j++) {
      const d = s[j]
      if (j === i || !d || tops[j] !== c || d.length >= cap) continue
      const k = Math.min(n, cap - d.length)
      const dm = runs[j] === d.length
      if (mono && !fromTray && dm && a.length > d.length) continue // the smaller pile joins the bigger one
      let v = k === n ? 50 : 14
      if (dm) v += 12
      if (dm && d.length + k === cap) v = 100 + k
      if (fromTray) v += 25
      if (mono && !fromTray) v += 14
      if (k === n) v += opens * 10
      out.push([i, j, k, v, dm && k === n])
    }
    if (emptyPlate >= 0 && !mono) out.push([i, emptyPlate, n, 16 + opens * 12 + n * 2, false])
    if (emptyPlate >= 0 && fromTray) out.push([i, emptyPlate, n, 6, false])
    if (emptyTray >= 0 && !fromTray) {
      if (n === 1 && !(mono && emptyPlate >= 0)) out.push([i, emptyTray, 1, 9 + opens * 14 + (mono ? 12 : 0), false])
      else if (n > 1) out.push([i, emptyTray, 1, 2, false])
    }
  }
  return out
}

function apply(s, m, plate, cap) {
  const t = s.slice()
  const a = s[m[0]]
  t[m[0]] = a.slice(0, a.length - m[2])
  const d = s[m[1]].concat(a.slice(a.length - m[2]))
  t[m[1]] = m[1] < plate && d.length === cap && run(d) === cap ? null : d
  return t
}

const done = (s) => s.every((b) => !b || !b.length)

function keyOf(s, plate) {
  const p = [], q = []
  for (let i = 0; i < s.length; i++) (i < plate ? p : q).push(s[i] ? '|' + String.fromCharCode(...s[i].map((c) => 65 + c)) : '#')
  return p.sort().join('') + '~' + q.sort().join('')
}

// Depth first, best looking move first; a whole run joining a one-colour bolt is always taken at once.
function solve(start, plate, cap, limit, rand, noise) {
  const seen = new Set()
  let nodes = 0
  const way = []
  const go = (s) => {
    if (done(s)) return true
    if (++nodes > limit) return false
    const k = keyOf(s, plate)
    if (seen.has(k)) return false
    seen.add(k)
    let ms = moves(s, plate, cap)
    const sure = ms.find((m) => m[4])
    if (sure) ms = [sure]
    else {
      if (noise) for (const m of ms) m[3] += (rand() - 0.5) * noise
      ms.sort((x, y) => y[3] - x[3])
    }
    for (const m of ms) {
      way.push([m[0], m[1]])
      if (go(apply(s, m, plate, cap))) return true
      way.pop()
      if (nodes > limit) return false
    }
    return false
  }
  return go(start) ? { moves: way.length, nodes, way } : null
}

// A careless player: likes good-looking moves, no look-ahead, never undoes. Share of games won.
function careless(start, plate, cap, games, rand) {
  const limit = start.reduce((n, b) => n + b.length, 0) * 3
  let won = 0
  for (let g = 0; g < games; g++) {
    let s = start, last = null, idle = 0, gone = 0
    for (let i = 0; i < limit; i++) {
      const ms = moves(s, plate, cap)
      let best = null, bv = -1e9
      for (const m of ms) {
        if (last && m[0] === last[1] && m[1] === last[0]) continue
        const v = m[3] + (rand() + rand() + rand() - 1.5) * 22
        if (v > bv) { bv = v; best = m }
      }
      if (!best) break
      if (s === start) s = start.map((b) => b.slice())
      const a = s[best[0]], d = s[best[1]]
      for (let k = 0; k < best[2]; k++) d.push(a.pop())
      if (best[1] < plate && d.length === cap && run(d) === cap) { s[best[1]] = null; gone++ }
      last = best
      idle = s[best[1]] === null || best[4] ? 0 : idle + 1
      if (idle > 40) break // shuffling back and forth: this game is lost
      if (gone && done(s)) { won++; break }
    }
  }
  return won / games
}

// ---------- baking ----------

function bakeLevel(lv, seed, games) {
  const p = params(lv)
  const rand = rng(seed)
  let best = null
  // Every colour fills whole bolts, so the free room is always one or more whole bolts' worth.
  let room = p.cap
  const lo = p.cap, hi = p.cap * 3
  for (let tries = 0; tries < 14; tries++) {
    const bolts = deal(p, room, rand)
    if (!bolts) continue
    const start = bolts.concat(Array.from({ length: TRAYS }, () => []))
    let sol = solve(start, p.bolts, p.cap, 1200, rand, 0)
    if (!sol) { if (tries % 3 === 2) room = Math.min(hi, room + p.cap); continue }
    let share = careless(start, p.bolts, p.cap, 24, rand)
    if (Math.abs(share - p.target) < 0.2) share = careless(start, p.bolts, p.cap, games, rand)
    const miss = Math.abs(share - p.target)
    if (!best || miss < best.miss) best = { bolts, share, miss, p, start, room, nodes: sol.nodes, sol }
    if (miss < 0.06) break
    if (share < p.target) room = Math.min(hi, room + p.cap)
    else room = Math.max(lo, room - p.cap)
  }
  if (!best) return null
  for (let i = 0; i < 8; i++) { // the shortest of several answers is the par
    const s = solve(best.start, best.p.bolts, best.p.cap, 600, rand, 14)
    if (s && s.moves < best.sol.moves) best.sol = s
  }
  const h = hide(best.bolts, best.p.hide, rand)
  const word = (b, i) => b.map((c, j) => String.fromCharCode((h[i][j] ? 65 : 97) + c)).join('')
  return { cap: best.p.cap, par: best.sol.moves, win: Math.round(best.share * 100), bolts: best.bolts.map(word) }
}

// The first two are laid out by hand: one colour to finish, then the small bolts' first use.
const FIRST = [
  { cap: 3, par: 3, win: 100, bolts: ['aab', 'bba', ''] },
  { cap: 3, par: 5, win: 100, bolts: ['abb', 'bca', 'cca', ''] },
]

function bake(shard, of, keep = '') {
  const t0 = Date.now()
  const blocks = keep && fs.existsSync(keep) ? JSON.parse(fs.readFileSync(keep, 'utf8')) : {}
  for (let b = 0; b * BLOCK < LEVELS; b++) {
    if (b % of !== shard || blocks[b]) continue
    const list = []
    for (let i = 1; i <= BLOCK; i++) {
      const lv = b * BLOCK + i
      let l = null
      for (let r = 0; !l; r++) l = bakeLevel(lv, lv * 7919 + r * 104729 + GEN, 120)
      list.push(l)
    }
    // the first block keeps its order (it grows from three bolts); the others go from easy to hard
    if (b === 0) FIRST.forEach((l, i) => { list[i] = l })
    if (b > 0) list.sort((x, y) => y.win - x.win || x.bolts.length - y.bolts.length)
    blocks[b] = list
    if (keep) fs.writeFileSync(keep, JSON.stringify(blocks)) // a stopped bake goes on from here
    process.stderr.write(`  block ${b} (${((Date.now() - t0) / 1000).toFixed(0)} s): win ${list.map((l) => l.win).join(' ')}\n`)
  }
  return blocks
}

function write(blocks) {
  delete blocks.tried
  const levels = Object.keys(blocks).map(Number).sort((a, b) => a - b).flatMap((b) => blocks[b])
  if (levels.length !== LEVELS) throw new Error(`${levels.length} levels, expected ${LEVELS}`)
  fs.mkdirSync(path.dirname(OUT), { recursive: true })
  fs.writeFileSync(OUT, '{"gen":' + GEN + ',"levels":[\n' + levels.map((l) => JSON.stringify(l)).join(',\n') + '\n]}\n')
  console.log(`bolt_towers_bake: ${levels.length} levels -> ${path.relative(ROOT, OUT)} (${fs.statSync(OUT).size} bytes)`)
}

function report() {
  const { levels } = JSON.parse(fs.readFileSync(OUT, 'utf8'))
  console.log('levels      win%  min-max  bolts  colours  groups/bolt  free  hidden%   par')
  for (let i = 0; i < levels.length; i += 25) {
    const ls = levels.slice(i, i + 25)
    const avg = (f) => ls.reduce((s, l) => s + f(l), 0) / ls.length
    const wins = ls.map((l) => l.win)
    const all = (l) => l.bolts.join('')
    console.log(`${String(i + 1).padStart(3)}-${String(i + ls.length).padEnd(4)} ${avg((l) => l.win).toFixed(0).padStart(7)}  ${Math.min(...wins)}-${Math.max(...wins)}`.padEnd(28)
      + `${avg((l) => l.bolts.length).toFixed(1).padStart(5)} ${avg((l) => new Set(all(l).toLowerCase()).size).toFixed(1).padStart(7)} ${avg((l) => l.cap).toFixed(1).padStart(10)}`
      + ` ${avg((l) => l.bolts.length * l.cap - all(l).length).toFixed(1).padStart(8)} ${(avg((l) => [...all(l)].filter((c) => c < 'a').length / all(l).length) * 100).toFixed(0).padStart(7)} ${avg((l) => l.par).toFixed(0).padStart(7)}`)
  }
}

const args = process.argv.slice(2)
// --even part.json: levels far from their target (much easier or harder than their neighbours) are dealt again
// with other seeds, the closest one stays. Goes on where it stopped; writes the same file.
function even(file) {
  const blocks = JSON.parse(fs.readFileSync(file, 'utf8'))
  const tried = blocks.tried || {}
  for (let b = 1; b * BLOCK < LEVELS; b++) {
    const target = params(b * BLOCK + 5).target * 100
    if (tried[b]) continue
    let n = 0
    blocks[b].forEach((l, i) => {
      for (let r = 1; r <= 5 && Math.abs(blocks[b][i].win - target) > 15; r++) {
        const m = bakeLevel(b * BLOCK + i + 1, (b * BLOCK + i + 1) * 15485863 + r * 32452843, 120)
        if (m && Math.abs(m.win - target) < Math.abs(blocks[b][i].win - target)) { blocks[b][i] = m; n++ }
      }
    })
    blocks[b].sort((x, y) => y.win - x.win || x.bolts.length - y.bolts.length)
    tried[b] = 1
    fs.writeFileSync(file, JSON.stringify({ ...blocks, tried }))
    if (n) process.stderr.write(`  block ${b}: ${n} dealt again, target ${target.toFixed(0)}: win ${blocks[b].map((l) => l.win).join(' ')}\n`)
  }
}

if (args[0] === '--report') report()
else if (args[0] === '--merge') write(Object.assign({}, ...args.slice(1).map((f) => JSON.parse(fs.readFileSync(f, 'utf8')))))
else if (args[0] === '--try') { // --try 100 200 300: those levels only, to tune the curve
  for (const lv of args.slice(1).map(Number)) {
    const t = Date.now(), l = bakeLevel(lv, lv * 7919 + GEN, 120), p = params(lv)
    console.log(lv, JSON.stringify(p), l ? `win ${l.win} par ${l.par} free ${p.bolts * p.cap - l.bolts.join('').length}` : 'none', `${Date.now() - t} ms, cpu ${Math.round(process.cpuUsage().user / 1000)} ms so far`)
  }
} else if (args[0] === '--even') even(args[1])
else if (args[0] === '--shard') {
  const [k, n] = args[1].split('/').map(Number)
  fs.writeFileSync(args[3], JSON.stringify(bake(k, n, args[3])))
} else write(bake(0, 1))
