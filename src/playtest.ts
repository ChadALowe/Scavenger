// Automated playtest. Not part of the website build. In the dev server's browser console:
//   const t = await import('/src/playtest.ts'); t.measure(); t.playthrough(1);
import type Phaser from 'phaser';
import type { GameScene } from './scene';
import type { Action } from './controls';
import { TILE, clamp } from './geom';
import { AREAS, ARENA, CAMPS, WORLD, areaAt } from './level';
import { VIEW } from './view';
import type { Enemy } from './enemy';
import type { Begonia } from './begonia';
import { Pilot } from './pilot';
import { allMoves, tryMove, type Spot } from './planner';
import { World } from './world';
import { UPGRADES, priceOf } from './upgrades';
import { fresh, storage, type Save } from './save';

storage.on = false; // tests never touch a real save
export { Pilot, tryMove, allMoves }; // for looking into the bot's decisions

const { game, controls } = (window as unknown as { proto: { game: Phaser.Game; controls: typeof import('./controls').controls } }).proto;
const scene = () => game.scene.getScene('game') as GameScene;
let clock = performance.now();
/** Advance the game by hand. Without `draw` only the simulation runs, which is many times faster. */
export function frames(n: number, ms = 1000 / 60, draw = true) {
  game.loop.stop();
  for (let i = 0; i < n; i++) { clock += ms; if (draw) game.step(clock, ms); else game.scene.update(clock, ms); }
}
const hold = (...a: Action[]) => { controls.virtual = new Set(a); };
export function start(camp = 0, save: Partial<Save> = {}) { hold(); scene().close(); scene().begin({ ...fresh(), camp: CAMPS[camp].id, ...save }); frames(30); }
/** Stand on the floor at a tile position, with the enemies there awake for `settle` frames. */
export function at(x: number, floor: number, camp = 0, settle = 70) {
  start(camp);
  const p = scene().player;
  p.body.place(x * TILE, floor * TILE - 30);
  p.invuln = 1e9; frames(settle);
  p.invuln = 0; frames(1);
}
export function resume() { hold(); game.loop.start(game.step.bind(game)); }

/** A whole area (or columns x0 to x1 of it) as one picture, without hero or HUD. */
export function panorama(id: string, x0 = 0, x1 = Infinity) {
  start();
  const s = scene(), a = AREAS.find(a => a.id === id)!, cam = s.cameras.main, [top, bottom] = a.rows;
  const from = (a.x + x0) * TILE, to = (a.x + Math.min(a.w, x1)) * TILE, out = document.createElement('canvas');
  out.width = to - from; out.height = (bottom - top) * TILE;
  const g = out.getContext('2d')!, inner = { w: VIEW.w - 80, h: VIEW.h - 40 };
  s.show(() => ({ update() {}, destroy() {} })); // stands still
  s.photo = true;
  for (let y = 0; y < out.height; y += inner.h) for (let x = 0; x < out.width; x += inner.w) {
    const cx = Math.round(clamp(from + x - 40, 0, WORLD.w * TILE - VIEW.w)), cy = Math.round(clamp(top * TILE + y - 20, WORLD.top * TILE, WORLD.bottom * TILE - VIEW.h));
    cam.setScroll(cx, cy);
    frames(1);
    // Straight after drawing, before the browser clears the picture.
    const sx = from + x - cx, sy = top * TILE + y - cy;
    g.drawImage(game.canvas, sx, sy, inner.w, inner.h, x, y, inner.w, inner.h);
  }
  s.photo = false; s.close();
  return out.toDataURL('image/png');
}

/** Real jump and dodge distances at 60 and 144 frames per second. */
export function measure() {
  const out: Record<string, unknown> = {};
  for (const fps of [60, 144]) {
    const ms = 1000 / fps;
    const arc = (heldMs: number) => {
      start(); hold('right'); frames(fps / 2, ms, false);
      const p = scene().player, x0 = p.cx, y0 = p.cy;
      let top = y0, i = 0;
      hold('right', 'jump');
      do {
        frames(1, ms, false);
        if (++i * ms > heldMs) hold('right');
        top = Math.min(top, p.cy);
      } while ((i < 5 || !p.grounded) && i < fps * 2);
      return { height: Math.round(y0 - top), distance: Math.round(p.cx - x0), ms: Math.round(i * ms) };
    };
    const full = arc(2000), tap = arc(30);
    start(); const p = scene().player, x0 = p.cx;
    hold('dodge'); frames(1, ms, false); hold(); frames(fps, ms, false);
    out[fps] = { full, tap, dodge: Math.round(p.cx - x0) };
  }
  start();
  return out;
}

export interface Run {
  /** Ignore damage, to test the route alone. */
  god?: boolean;
  camp?: number;
  save?: Partial<Save>;
  /** How far out of its way it goes for scrap, in steps of 1/60 s. 0 = straight to the boss, Infinity = everything. */
  greed?: number;
  /** Upgrades in the order it wants them. Without a list it buys the cheapest first; [] buys nothing. */
  buy?: string[];
  seconds?: number;
  /** Throw firebombs at whoever hides behind something. Which weapons it carries is up to `save`: { taken: ['gear:hammer'], heavy: true }. */
  bombs?: boolean;
  /** Also list every hit taken. */
  hits?: boolean;
  /** Called every step, to watch something. `aim` is where the player is going. */
  watch?: (s: GameScene, frame: number, aim?: string) => void;
}
interface Aim { id: string; x: number; y: number; kind: 'camp' | 'item' | 'wall'; done: () => boolean; costs?: Map<Spot, number>; /** Travel left to the boss from there. */ onward?: number }

/** Plays the level: follows the planner's routes, fights by simple rules, picks up scrap and spends it at camps. */
export function playthrough(seed: number, o: Run = {}) {
  let r = seed * 7919 + 1;
  start(o.camp, o.save);
  const seeded = () => ((r = (r * 48271) % 2147483647) / 2147483647);
  const greed = o.greed ?? 240, areaOf = (x: number) => areaAt(x / TILE).id;
  const deaths: string[] = [], hurt: Record<string, number> = {}, stuck: string[] = [], log: string[] = [], times: Record<string, number> = {};
  const open = new World().cracked.map(c => c.id), all = new World(new Set(open)), after = new World(new Set([...open, ...AREAS.map(a => `boss:${a.id}`)])), inArena = (s: Spot) => !s.wall && s.x > (ARENA.left + 2) * TILE;
  let life: World | null = null, pilot!: Pilot, aims: Aim[] = [], main = new Map<Spot, number>(), given = new Set<string>();
  const now: { aim: Aim | null } = { aim: null };
  const hits: string[] = [];
  let wet = false, shots: { x: number; y: number }[] = [], canisters: { x: number; y: number }[] = [];
  let hp = 0, dead = false, f = 0, tick = 0, thrown = -1e9, later = 0, bossFrom = 0, idle = 0, duels: Record<string, number> = {}, last = { x: 0, y: 0 }, camps = new Set<string>(), foeCosts: { id: Enemy | null; map: Map<Spot, number>; at: number; base: number } = { id: null, map: new Map(), at: 0, base: 0 };

  for (; f < (o.seconds ?? 600) * 60 && !scene().won; f++) {
    const s = scene(), p = s.player, w = s.world;
    s.rng = seeded;
    if (s.screen) s.close(); // whatever was found needs no reading here
    if (life !== w) { // a new life: the same map, but the hero is elsewhere
      const first = !life; life = w;
      const at = CAMPS[s.campIndex];
      pilot = new Pilot(w, all, { x: at.x * TILE, y: at.y * TILE }, first ? undefined : pilot.atlas);
      main = pilot.costs(inArena, true);
      const near = (x: number, y: number, dx: number, up: number) => (q: Spot) => !q.wall && Math.abs(q.x - x) < dx && q.y > y - 8 && q.y < y + up;
      const item = (id: string, x: number, y: number, done: () => boolean, dx = 13, up = 50): Aim => ({ id, x, y, kind: 'item', done, costs: pilot.costs(near(x, y, dx, up)) });
      if (first) aims = [
        ...CAMPS.slice(1).map((c): Aim => ({ id: c.id, x: c.x * TILE, y: c.y * TILE, kind: 'camp', done: () => camps.has(c.id), costs: pilot.costs(near(c.x * TILE + 20, c.y * TILE, 40, 8), true) })),
        ...after.loot.map((l, i) => item(l.id, l.x, l.y, () => scene().world.loot[i].taken)),
        ...w.gear.map((g, i) => item(`gear:${g.id}`, g.x, g.y, () => scene().world.gear[i].taken)),
        ...w.crates.map((c, i) => item(c.id, c.x, c.y, () => scene().world.crates[i].broken, 44, 8)),
        ...w.cracked.map((c, i): Aim => ({ id: c.id, x: c.rect.x + c.rect.w / 2, y: c.rect.y + c.rect.h, kind: 'wall', done: () => scene().world.cracked[i].hits >= 3, costs: new Map() })),
      ];
      now.aim = null; hp = p.hp; dead = false; idle = 0;
      later = f + (seed * 9 + deaths.length * 23) % 160; // or it would live exactly the same life again
    }
    if (o.god) p.hp = s.stats.maxHp;
    if (p.hp < hp) {
      const foe = s.enemies.filter(e => Math.abs(e.cy - p.cy) < 90).sort((a, b) => Math.abs(a.cx - p.cx) - Math.abs(b.cx - p.cx))[0];
      const by: string = wet ? 'pit' : s.hazards.at(p.rect) ? 'cloud' : s.shots.length < shots.length && canisters.some(b => Math.abs(b.x - p.cx) < 90 && Math.abs(b.y - p.cy) < 90) ? 'blast' : w.burns({ ...p.rect, x: p.cx - 40, w: 80 }) ? 'jet' : shots.some(b => Math.abs(b.x - p.cx) < 50 && Math.abs(b.y - p.cy) < 60) ? 'shot' : s.hazards.roots.some(r => r.t > 600 && Math.abs(r.x - p.cx) < 36) ? 'root' : foe ? foe.constructor.name.toLowerCase() + (s.boss ? `:${foe.state}` : '') : '?';
      const key = `${areaOf(p.cx)} ${by}`;
      hurt[key] = (hurt[key] ?? 0) + hp - p.hp;
      hits.push(`${(f / 60).toFixed(0)}s ${areaOf(p.cx)} ${(p.cx / TILE - areaAt(p.cx / TILE).x).toFixed(0)} ${by} -${hp - p.hp}`);
    }
    wet = w.drowns(p.rect) || w.spiked(p.rect);
    shots = s.shots.filter(b => !b.friendly).map(b => ({ x: b.x, y: b.y }));
    canisters = s.shots.filter(b => !b.friendly && b.kind === 'canister').map(b => ({ x: b.x, y: b.y }));
    hp = p.hp;
    if (p.state === 'dead' && !dead) { dead = true; deaths.push(`${areaOf(p.cx)} ${(p.cx / TILE - areaAt(p.cx / TILE).x).toFixed(0)}`); }
    times[areaOf(p.cx)] = (times[areaOf(p.cx)] ?? 0) + 1 / 60;
    if (s.boss && !bossFrom && p.cx > ARENA.left * TILE) bossFrom = f;
    if (s.boss && !s.boss.dead) duels[s.boss.title] = (duels[s.boss.title] ?? 0) + 1 / 60;

    // Camps: note the time, and build something.
    const camp = CAMPS[s.campIndex];
    if (s.bench && !camps.has(camp.id)) {
      camps.add(camp.id);
      const got = () => { const list = o.buy ? o.buy.map(id => UPGRADES.find(u => u.id === id)!) : [...UPGRADES].sort((a, b) => (priceOf(a, s.save.upgrades) ?? 1e9) - (priceOf(b, s.save.upgrades) ?? 1e9)); const u = list.find(u => priceOf(u, s.save.upgrades) !== null); return u && priceOf(u, s.save.upgrades)! <= s.save.scrap ? u : null; };
      const had = s.save.scrap, bought: string[] = [];
      for (let u = got(); u; u = got()) { s.buy(u.id, priceOf(u, s.save.upgrades)!); bought.push(u.id); }
      log.push(`${camp.id} ${Math.round(f / 60)}s scrap ${had}${bought.length ? ' -> ' + bought.join('+') : ''}`);
      hp = p.hp;
    }

    const keys = f < later ? new Set<Action>() : decide(s, p);
    hold(...keys);
    o.watch?.(s, f, now.aim?.id);
    frames(1, 1000 / 60, false);

    // Not getting anywhere: say where, and give up on that goal.
    if (Math.hypot(p.cx - last.x, p.cy - last.y) > 40 || p.state === 'dead' || (s.boss && !s.boss.dead)) { last = { x: p.cx, y: p.cy }; idle = 0; }
    else if (++idle > 60 * 14) {
      stuck.push(`${areaOf(p.cx)} x ${(p.cx / TILE - areaAt(p.cx / TILE).x).toFixed(1)} y ${(p.body.feet / TILE).toFixed(1)} on the way to ${now.aim?.id ?? 'the boss'}`);
      if (now.aim && now.aim.kind !== 'camp') { given.add(now.aim.id); now.aim = null; idle = 0; } else break;
    }
  }

  function decide(s: GameScene, p: GameScene['player']): Set<Action> {
    const keys = new Set<Action>(), pulse = tick++ % 8 < 4, feet = p.body.feet;
    if (p.state === 'dead') return keys;
    const clear = (e: { cx: number; cy: number }) => { const n = Math.ceil(Math.hypot(e.cx - p.cx, e.cy - p.cy) / 16); for (let i = 1; i < n; i++) if (s.solidAt(p.cx + (e.cx - p.cx) * i / n, p.cy + (e.cy - p.cy) * i / n)) return false; return true; };
    const floor = (d: number) => !!s.boss || s.firmAt(p.cx + d * 26, feet + 6);
    const has = (id: string) => s.save.upgrades[id] ?? 0, face = (d: number) => { if (Math.sign(d) !== p.facing) keys.add(d > 0 ? 'right' : 'left'); };
    const boss = s.boss && !s.boss.dead ? s.boss : null, bud = (e: Enemy) => e.constructor.name === 'Bud', shut = (e: Enemy) => e.constructor.name === 'Begonia' && !(e as Begonia).open; // nothing to hit but its pot
    const aloft = (e: Enemy) => e.flies || (bud(e) && p.cy - e.cy > 52), room = (d: number) => !s.solidAt(p.cx + d * 110, p.cy);
    const near = s.enemies.filter(e => !e.dead && !aloft(e) && !e.high && !shut(e) && Math.abs(e.cy - p.cy) < 100 && Math.abs(e.cx - p.cx) < 340 && clear(e)).sort((a, b) => Math.abs(a.cx - p.cx) - Math.abs(b.cx - p.cx))[0];
    const dx = near ? near.cx - p.cx : Infinity, gap = near ? Math.abs(dx) - near.w / 2 : Infinity, side = dx > 0 ? 1 : -1;
    const go = (d: number) => { if (floor(d)) keys.add(d > 0 ? 'right' : 'left'); };
    const is = (kind: string) => near?.constructor.name === kind, guarded = !!near && near.guarded(side), early = p.hammer ? 95 : 60; // the hammer takes longer
    const incoming = s.shots.find(b => !b.friendly && b.kind !== 'canister' && Math.abs(b.x - p.cx) < early && Math.abs(b.y - p.cy) < 60);
    const rules = () => {
      const over = p.grounded || [1, 2, 3, 4].some(i => s.firmAt(p.cx, feet + i * 30));
      if ((incoming?.kind === 'bullet' || incoming?.kind === 'spore' || incoming?.kind === 'glass') && over && p.state !== 'dodge') { if (pulse) keys.add('attack'); keys.add(incoming.x > p.cx ? 'right' : 'left'); return true; }
      if (!p.grounded && pilot.busy) return false; // finish the jump first
      const biter = s.enemies.find(e => !e.dead && ((e.state === 'tellBite' && e.t > 380) || e.state === 'bite') && Math.hypot(e.cx - p.cx, e.cy - p.cy) < 240);
      if (biter && p.grounded) { const d = p.cx < biter.cx ? -1 : 1; go(room(d) ? d : -d); if (pulse) keys.add('dodge'); return true; }
      const root = s.hazards.roots.find(r => r.t > 0 && r.t < 980 && Math.abs(r.x - p.cx) < 34);
      if (root && p.grounded) { const d = p.cx < root.x ? -1 : 1; go(room(d) ? d : -d); if (root.t > 420 && pulse) keys.add('dodge'); return true; }
      if (incoming?.kind === 'wave') { keys.add('jump'); if (near) go(side); return true; }
      const smog = s.hazards.at({ x: p.cx - 36, y: p.body.y - 8, w: 72, h: 72 });
      if (smog && p.grounded && p.state !== 'attack') { const d = p.cx < smog.x ? -1 : 1; if (floor(d)) go(d); else if (floor(-d)) { go(-d); if (pulse) keys.add('dodge'); } return true; } // out of the spores, and wait
      const above = s.enemies.find(e => !e.dead && ((e.high && (e.state === 'tell' || e.state === 'tellDrop')) || e.state === 'drop') && Math.abs(e.cx - p.cx) < (e.w > 60 ? e.w / 2 + 26 : 44) && e.cy < p.cy);
      if (above && p.grounded) { const d = p.cx < above.cx ? -1 : 1, way = floor(d) ? d : -d; go(way); if (above.t > 200 && pulse) keys.add('dodge'); return true; }
      const can = s.shots.find(b => b.kind === 'canister' && !b.friendly && Math.abs(b.x - p.cx) < 90 && Math.abs(b.y - p.cy) < 80);
      if (can && p.state !== 'dodge') { // knock it away, or get out from under it
        const d = can.x - p.cx;
        if (can.fuse !== undefined && Math.abs(d) < 56) { if (Math.abs(d) > 14) face(d); if (pulse) keys.add('attack'); return true; }
        if (can.fuse === undefined && Math.abs(d) < 60) { go(d > 0 ? -1 : 1); return true; }
      }
      const bird = s.enemies.filter(e => !e.dead && aloft(e) && Math.abs(e.cx - p.cx) < 190 && e.cy < p.cy && p.cy - e.cy < 130 && clear(e)).sort((a, b) => Math.abs(a.cx - p.cx) - Math.abs(b.cx - p.cx))[0];
      if (bird && (!near || gap > 120)) {
        const d = bird.cx - p.cx, up = p.cy - bird.cy;
        if (!p.grounded) { keys.add('jump'); face(d || 1); if (Math.abs(up) < 26 && pulse) keys.add(p.ammo > 0 && Math.abs(d) > 50 ? 'shoot' : 'attack'); return true; }
        if (Math.abs(d) <= 120) { face(d || 1); if (pulse) keys.add('jump'); return true; }
        if (floor(Math.sign(d))) { go(d); return true; }
      }
      if (p.kits > 0 && p.hp <= Math.min(s.stats.maxHp - 2, 3) && p.grounded && (gap > 220 || ['back', 'limp'].includes(boss?.state ?? '')) && !s.bench) { if (pulse) keys.add('use'); return true; }
      if (boss?.high) { const d = p.cx - boss.cx, far = Math.abs(d); if (far < 74) go(room(Math.sign(d)) ? Math.sign(d) : -Math.sign(d)); else if (far > 150) go(-Math.sign(d)); else face(-d); return true; } // beside it, where the crystals come down
      if (!near) return false;
      // The heavy round, when there is room to charge it at someone who can take it.
      if (has('breach') && near.hp >= 8 && side === p.facing && gap > 70 && gap < 330 && Math.abs(near.cy - p.cy) < 50 && p.state === 'move' && p.ammo >= (p.aim > 0 ? 2 : 3)) { if (!p.charged) keys.add('shoot'); return true; }
      if (is('Spitter') && near.state === 'tellPuff' && near.t > 220 && gap < 60) { go(-side); if (pulse) keys.add('dodge'); return true; }
      if (near.state === 'tellSnap' && near.t > 210 && gap < 90) { go(side); if (pulse) keys.add('dodge'); return true; }
      if (['charge', 'leap', 'slam', 'bash', 'spin'].includes(near.state) && gap < 75) { go(side); if (pulse) keys.add('dodge'); return true; }
      if ((is('Brute') || is('Warden')) && near.state === 'tell' && near.t > (is('Brute') ? 380 : 250) && gap < 80) { go(side); if (pulse) keys.add('dodge'); return true; }
      if (o.bombs && p.bombs > 0 && (guarded || is('Spitter')) && gap > 80 && gap < 180 && Math.abs(near.feet - feet) < 8 && !s.shots.some(b => b.kind === 'bottle') && tick - thrown > 160) { face(side); if (pulse && side === p.facing) { keys.add('bomb'); thrown = tick; } return true; }
      if (gap < (p.hammer ? 62 : 40) && Math.abs(near.cy - p.cy) < 60) {
        if (guarded && !p.hammer && !is('Warden')) { if (gap < 25) go(-side); } else { if (side !== p.facing) keys.add(side > 0 ? 'right' : 'left'); if (pulse) keys.add('attack'); }
        return true;
      }
      if (gap < (p.shotgun ? 110 : 230) && !guarded && p.ammo > 0 && Math.abs(near.cy - p.cy) < 30 && s.boss?.state !== 'charge') { if (side !== p.facing) keys.add(side > 0 ? 'right' : 'left'); if (pulse) keys.add('shoot'); return true; }
      // Close in on anyone standing on the same floor.
      if (gap < 260 && Math.abs(near.feet - feet) < 8) {
        for (let x = 24; x < Math.abs(dx); x += 24) if (!s.firmAt(p.cx + side * x, feet + 6)) return false;
        if (!guarded || p.hammer || is('Warden') || gap > 44) go(side);
        return true;
      }
      return false;
    };
    if (rules()) { pilot.stop(); return keys; }
    if (boss) { const to = near ?? s.enemies.filter(e => !e.dead && !shut(e)).sort((a, b) => Math.abs(a.cx - p.cx) - Math.abs(b.cx - p.cx))[0]; if (to && Math.abs(to.cx - p.cx) > 60) go(Math.sign(to.cx - p.cx)); return keys; }

    // Locked in: go to whoever is left.
    if (s.locked) {
      const { rivals } = s, far = (e: Enemy) => Math.hypot(e.cx - p.cx, e.cy - p.cy);
      const foe = rivals.find(e => e === foeCosts.id) ?? rivals.sort((a, b) => far(a) - far(b))[0]; // one at a time
      if (!foe) return keys;
      if (foeCosts.id !== foe || Math.abs(foeCosts.at - foe.cx) > 60 || Math.abs(foeCosts.base - foe.base) > 30) foeCosts = { id: foe, at: foe.cx, base: foe.base, map: pilot.costs(q => !q.wall && Math.abs(q.x - foe.cx) < 70 && Math.abs(q.y - foe.base) < 40) };
      return pilot.steer(p, foeCosts.map);
    }

    // Where to next? Whatever is closest among the next camp and scrap worth the detour; then the boss.
    const here = pilot.spot(p.cx, feet);
    if (!pilot.busy && p.grounded && here && (!now.aim || now.aim.done())) {
      const rest = main.get(here) ?? Infinity;
      now.aim = null;
      let best = Infinity;
      for (const a of aims) {
        if (a.done() || given.has(a.id) || (!greed && a.kind !== 'camp')) continue;
        if (a.kind === 'wall') { const c = s.world.cracked.find(c => c.id === a.id)!; if (!a.costs!.size) a.costs = pilot.costs(q => !q.wall && q.x > c.rect.x - 40 && q.x < c.rect.x + c.rect.w + 40 && q.y > c.rect.y + 20 && q.y < c.rect.y + c.rect.h + 34); }
        const there = a.costs!.get(here);
        if (there === undefined) continue;
        if (a.onward === undefined) { const goal = [...a.costs!].find(([, c]) => c === 0)?.[0]; a.onward = goal ? main.get(goal) ?? Infinity : Infinity; }
        const { onward } = a;
        if (there + onward - rest > (a.kind === 'camp' ? 900 : greed)) continue;
        const far = there + (greed === Infinity ? AREAS.indexOf(areaAt(a.x / TILE)) * 1e5 : 0); // to get everything, finish an area before moving on
        if (far < best) { best = far; now.aim = a; }
      }
    }
    // Things to hit on the way: crates, and walls that are in the way or wanted.
    const swing = (x: number) => { if (Math.sign(x - p.cx) !== p.facing) keys.add(x > p.cx ? 'right' : 'left'); if (pulse) keys.add('attack'); };
    if (p.grounded && !pilot.busy) {
      const crate = greed > 0 && s.world.crates.find(c => !c.broken && Math.abs(c.x - p.cx) < 52 && Math.abs(c.y - feet) < 10);
      if (crate) { swing(crate.x); return keys; }
      const wall = s.world.cracked.find(c => c.hits < 3 && (now.aim?.id === c.id || pilot.waited > 30) && p.cx > c.rect.x - 56 && p.cx < c.rect.x + c.rect.w + 56 && feet > c.rect.y && feet < c.rect.y + c.rect.h + 36);
      if (wall && (now.aim?.id !== wall.id || (now.aim.costs!.get(here!) ?? 1) === 0)) { swing(wall.rect.x + wall.rect.w / 2); return keys; }
    }
    if (p.state === 'attack') return keys;
    return pilot.steer(p, now.aim ? now.aim.costs! : main);
  }

  hold();
  const s = scene();
  return {
    seed, won: s.won, seconds: Math.round(f / 60), deaths, hurt, times: Object.fromEntries(Object.entries(times).map(([k, v]) => [k, Math.round(v)])), boss: bossFrom ? Math.round((f - bossFrom) / 60) : 0, duels: Object.fromEntries(Object.entries(duels).map(([k, v]) => [k, Math.round(v)])),
    hits: o.hits ? hits : undefined, scrap: s.save.scrap, camps: log, secrets: s.save.secrets.length, stuck, missed: greed === Infinity ? aims.filter(a => !a.done()).map(a => a.id) : undefined,
  };
}
