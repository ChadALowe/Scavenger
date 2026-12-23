#!/usr/bin/env node
// Checks the level with the hero's real movement code: node tools/check-level.mjs [area] [--route]
// --route also prints the fastest way through each area, where unplanned shortcuts show up.
// Finds places nobody can reach, traps nobody can leave, jumps that are too tight, and things placed in walls or in mid-air.
import { Worker, isMainThread, parentPort, workerData } from 'node:worker_threads';
import './ts.mjs';
const { Atlas, allMoves, tryMove } = await import('../src/planner.ts');
const { World } = await import('../src/world.ts');
const { AREAS, CAMPS, ARENA, gather, shift } = await import('../src/level.ts');
const { TILE, hits } = await import('../src/geom.ts');
const { T } = await import('../src/tuning.ts');

const start = CAMPS[0], last = ARENA.left + 2, goal = s => !s.wall && s.x > last * TILE;

// Loose scrap is taken by touch, so passing by counts: anywhere the hero's body can be.
const touch = (spots, x, y) => spots.some(s => Math.abs(s.x - x) < 26 && y > s.y - 76 && y < s.y + 6);

// Five searches of the whole level, each in a thread of its own: as built, with every cracked wall open, the same after
// the bosses on the way have taken their platforms with them, with a slightly weaker hero, and without dodging.
const everyWall = () => new Set(new World().cracked.map(c => c.id)), beaten = () => new Set([...everyWall(), ...AREAS.map(a => `boss:${a.id}`)]);
if (!isMainThread) {
  if (workerData === 'weak') Object.assign(T, { jumpSpeed: T.jumpSpeed * 0.96, runSpeed: T.runSpeed * 0.93, wallJumpY: T.wallJumpY * 0.96 });
  const world = new World(workerData === 'open' ? everyWall() : workerData === 'after' ? beaten() : undefined), atlas = new Atlas(world.env, workerData === 'plain' ? m => m.dodge < 0 : undefined);
  atlas.explore(start.x * TILE, start.y * TILE);
  const cost = atlas.costs(goal), route = [], spots = [...atlas.spots.values()];
  for (let s = spots[0]; workerData === 'main' && cost.get(s) > 0 && route.length < 9000;) {
    const e = s.out.filter(e => cost.has(e.to)).reduce((a, b) => (b.time + cost.get(b.to) < a.time + cost.get(a.to) ? b : a));
    const how = s.wall ? 'wall' : e.move.drop ? 'drop' : e.move.jump >= 0 ? (e.move.dodge >= 0 ? 'jump+dodge' : 'jump') : '';
    route.push({ x: s.x, y: s.y, time: e.time, how, rise: Math.abs(e.to.y - s.y) > 4 });
    s = e.to;
  }
  // Scrap hanging in the air: does any move from anywhere near pass through it?
  const flying = workerData !== 'open' && workerData !== 'after' ? [] : world.loot.filter(l => !touch(spots, l.x, l.y)).filter(l => {
    const box = { x: l.x - 12, y: l.y - 26, w: 24, h: 26 };
    let got = false;
    const far = s => Math.hypot(s.x - l.x, s.y - l.y);
    for (const s of spots.filter(s => far(s) < 230).sort((a, b) => far(a) - far(b))) if (!got) for (const m of allMoves(s.wall)) { tryMove(world.env, atlas.ledges, s, m, -1, undefined, r => { got ||= hits(r, box); }); if (got) break; }
    return !got;
  }).map(l => l.id);
  parentPort.postMessage({ route, flying, spots: spots.map(s => ({ x: s.x, y: s.y, wall: s.wall, cost: cost.get(s) })) });
  process.exit();
}
const [main, full, after, weak, plain] = await Promise.all(['main', 'open', 'after', 'weak', 'plain'].map(mode => new Promise((done, fail) => new Worker(new URL(import.meta.url), { workerData: mode }).once('message', done).once('error', fail))));

const only = process.argv.slice(2).find(a => !a.startsWith('--')), route = process.argv.includes('--route');
const problems = [], notes = [], world = new World(everyWall());
const where = x => { const a = AREAS.find(a => x < a.x + a.w) ?? AREAS.at(-1); return { a, text: `${a.id} x ${(x - a.x).toFixed(1)}` }; };
const report = (list, x, y, text) => { const w = where(x); if (!only || w.a.id === only) list.push(`${w.text}, y ${Math.round(y * 10) / 10}: ${text}`); };

// --- the route, and everything worth reaching -----------------------------------------------------------------------
const near = (spots, x, y, dx = 0.8, dy = 0.3) => spots.find(s => !s.wall && Math.abs(s.x / TILE - x) < dx && Math.abs(s.y / TILE - y) < dy);

if (!main.spots.some(goal)) problems.push('The boss cannot be reached.');
if (!after.spots.some(goal)) problems.push('The way on is gone once the bosses on the way have fallen.');
for (const c of CAMPS) if (!near(main.spots, c.x, c.y)) report(problems, c.x, c.y, 'camp cannot be reached');
for (const l of world.loot) if (full.flying.includes(l.id)) report(problems, l.x / TILE, l.y / TILE, `scrap (${l.amount}) cannot be reached`);
for (const l of new World(beaten()).loot) if (after.flying.includes(l.id)) report(problems, l.x / TILE, l.y / TILE, `scrap (${l.amount}) cannot be reached once the area's boss has fallen`);
for (const c of world.crates) if (!full.spots.some(s => !s.wall && Math.abs(s.x - c.x) < 80 && Math.abs(s.y - c.y) < 50)) report(problems, c.x / TILE, c.y / TILE, 'crate cannot be reached');
const finds = [...world.gear, ...gather(a => a.notes, ([id, x, y, how], a) => ({ id, x: (x + a.x) * TILE, y: y * TILE, wall: how === 'wall' }))];
for (const f of finds) if (!full.spots.some(s => !s.wall && Math.abs(s.x - f.x) < 20 && s.y > f.y - 6 && s.y < f.y + (f.wall ? 56 : 6))) report(problems, f.x / TILE, f.y / TILE, `${f.id} cannot be reached`);
for (const c of world.cracked) if (!main.spots.some(s => !s.wall && s.x > c.rect.x - 60 && s.x < c.rect.x + c.rect.w + 60 && s.y > c.rect.y && s.y < c.rect.y + c.rect.h + 40)) report(problems, c.box[0], c.box[1], 'cracked wall cannot be reached to break it');
const stuck = new Map();
for (const s of [...full.spots, ...after.spots]) if (!s.wall && s.cost === undefined) { const k = `${Math.floor(s.x / TILE / 4)},${Math.round(s.y / TILE / 3)}`; if (!stuck.has(k)) stuck.set(k, s); }
for (const s of [...stuck.values()].slice(0, 12)) report(problems, s.x / TILE, s.y / TILE, 'the hero can get here but never back to the route');

// The main route must not need perfect play: everything a little weaker still has to work.
if (!weak.spots.some(goal)) {
  const far = weak.spots.reduce((a, b) => (b.x > a.x ? b : a));
  report(problems, far.x / TILE, far.y / TILE, 'main route is too tight after here (fails with a slightly weaker jump)');
}
if (!plain.spots.some(goal)) {
  const far = plain.spots.reduce((a, b) => (b.x > a.x ? b : a));
  report(notes, far.x / TILE, far.y / TILE, 'the main route needs a dodge after here');
}
for (const c of CAMPS) if (near(main.spots, c.x, c.y) && !near(weak.spots, c.x, c.y)) report(problems, c.x, c.y, 'getting to this camp is too tight');

// --- things placed wrong ---------------------------------------------------------------------------------------------
const { grid, lifts, ledges, jets } = world;
const floorAt = (x, y) => grid.at(Math.floor(x), y) || ledges.some(l => !lifts.includes(l) && Math.abs(l.y / TILE - y) < 0.01 && x >= l.x / TILE && x <= (l.x + l.w) / TILE);
const size = { hound: 1, scavenger: 2, brute: 3, magpie: 5, warden: 2, crawler: 2, spitter: 2, chandelier: 4, begonia: 2 };
/** The lowest free row under the ceiling over a place, or null where there is none a crawler could hang from. */
const roof = (x, y) => { for (let r = y - 1; r > y - 14; r--) if (grid.at(Math.floor(x), r - 1)) return r; return null; };
const spawns = [...gather(a => a.spawns, (s, a) => [s, a]), ...gather(a => a.fights, (f, a) => f.waves.flat().map(s => [s, a])).flat()];
for (const [[kind, x, y, from, to], a] of spawns) {
  if (x < from || x > to) report(problems, x + a.x, y, `${kind} starts outside its own stretch`);
  if (kind === 'crawler' && roof(x + a.x, y) === null) report(problems, x + a.x, y, 'no ceiling for the crawler');
  for (let i = from + 0.1; i < to; i += 0.5) {
    if (kind !== 'magpie' && !floorAt(i + a.x, y)) { report(problems, i + a.x, y, `no floor under the ${kind}'s stretch`); break; }
    let blocked = false;
    for (let j = kind === 'magpie' ? 3 : 1; j <= size[kind]; j++) blocked ||= grid.at(Math.floor(i + a.x), y - j);
    if (blocked) { report(problems, i + a.x, y, `a wall inside the ${kind}'s stretch`); break; }
    if (kind === 'crawler' && roof(i + a.x, y) !== roof(x + a.x, y)) { report(problems, i + a.x, y, 'the ceiling is not level over the crawler'); break; }
  }
}
for (const l of lifts) for (let k = 0; k <= 1; k += 0.05) {
  const x = l.ax + (l.bx - l.ax) * k, y = l.ay + (l.by - l.ay) * k;
  let hit = false;
  for (let i = 4; i < l.w; i += 12) for (let j = -62; j < 8; j += 10) hit ||= grid.solid(x + i, y + j);
  if (hit) { report(problems, x / TILE, y / TILE, 'a lift would crush its rider here'); break; }
}
for (const c of CAMPS) {
  if (!floorAt(c.x, c.y)) report(problems, c.x, c.y, 'camp has no floor');
  if (jets.some(j => Math.abs((j.x + j.w / 2) / TILE - c.x) < 3 && Math.abs(j.y / TILE - c.y) < 4)) report(problems, c.x, c.y, 'steam or sparks next to a camp');
}
for (const c of world.crates) if (!floorAt(c.x / TILE, c.y / TILE)) report(problems, c.x / TILE, c.y / TILE, 'crate has no floor');
for (const f of finds) if (f.wall ? grid.solid(f.x, f.y) : !floorAt(f.x / TILE, f.y / TILE) || grid.solid(f.x, f.y - 8)) report(problems, f.x / TILE, f.y / TILE, `${f.id} is in the wrong place`);
for (const [id, box] of gather(a => a.calls, ([id, at], a) => [id, shift(at, a)])) if (!main.spots.some(s => s.x > box[0] * TILE && s.x < (box[0] + box[2]) * TILE && s.y > box[1] * TILE && s.y - 60 < (box[1] + box[3]) * TILE)) report(problems, box[0], box[1], `nobody would hear "${id}" on the radio`);
for (const [list, name] of [[world.crates, 'crate'], [world.loot, 'scrap']]) for (const o of list) if (grid.solid(o.x, o.y - 8)) report(problems, o.x / TILE, o.y / TILE, `${name} is inside a wall`);

// --- the fastest way through ------------------------------------------------------------------------------------------
if (route) {
  const legs = new Map();
  for (const s of main.route) {
    const { a } = where(s.x / TILE), leg = legs.get(a) ?? { time: 0, stops: [] };
    legs.set(a, leg);
    leg.time += s.time;
    if (s.how || s.rise) leg.stops.push(`${(s.x / TILE - a.x).toFixed(1)},${(s.y / TILE).toFixed(1)}${s.how && ` ${s.how}`}`);
  }
  for (const [a, { time, stops }] of legs) if (!only || a.id === only) console.log(`${a.id}: ${(time / 60).toFixed(1)} s\n  ${stops.join(' > ')}`);
}

const loot = world.loot.reduce((n, l) => n + l.amount, 0), crates = world.crates.reduce((n, c) => n + c.scrap, 0);
console.log(`${main.spots.length} places, ${CAMPS.length} camps, fastest run to the boss about ${Math.round((main.spots[0].cost ?? 0) / 60)} s. Scrap lying around ${loot}, in crates ${crates}.`);
for (const n of notes) console.log(`note     ${n}`);
for (const p of problems) console.log(`PROBLEM  ${p}`);
if (!problems.length) console.log('No problems found.');
process.exitCode = problems.length ? 1 : 0;
