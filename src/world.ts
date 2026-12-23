// The level's moving parts, and what has been broken or taken. No drawing in here, so the level checker can use it too.
import { Crumble, Grid, Lift, type Body, type Ledge } from './body';
import { TILE, hits, px, type Box, type Rect } from './geom';
import { WORLD, gather, shift } from './level';
import type { Env } from './planner';
import type { Gear } from './weapons';

/** Steam and sparks show a warning for this long before they hurt. */
export const WARN = 800;
export interface Jet extends Rect { on: number; off: number; phase: number; kind: 'steam' | 'arc'; from: 'left' | 'right' | 'up' | 'down'; broken?: boolean }
/** Things on the floor: x is the middle, y the bottom, in px. */
export interface Crate { id: string; x: number; y: number; scrap: number; broken: boolean }
export interface Loot { id: string; x: number; y: number; amount: number; taken: boolean }
export interface Cracked { id: string; box: Box; rect: Rect; hits: number }
export interface Find { id: Gear; x: number; y: number; taken: boolean }
export const CRACKED_HITS = 3;

export class World {
  readonly grid = new Grid(WORLD.w, WORLD.top, WORLD.bottom);
  readonly lifts: Lift[];
  readonly crumbles: Crumble[];
  readonly ledges: Ledge[];
  readonly water: Rect[];
  readonly spikes: Rect[];
  readonly jets: Jet[];
  readonly crates: Crate[];
  readonly loot: Loot[];
  readonly cracked: Cracked[];
  readonly gear: Find[];
  /** Platforms and jets that go when the boss of their area comes: see `sham` in areas/area.ts. */
  private readonly shams: { area: string; ledge?: Ledge; jet?: Jet }[] = [];
  /** ms of game time. Stops while the game is paused. */
  clock = 0;

  constructor(taken: ReadonlySet<string> = new Set()) {
    gather(a => a.solids, (b, a) => this.grid.fill(shift(b, a)));
    const still = gather(a => a.platforms, ([x, y, w, look], a) => {
      const ledge: Ledge = { x: (x + a.x) * TILE, y: y * TILE, w: w * TILE, dx: 0, dy: 0, on: true, still: true };
      if (look === 'sham') this.shams.push({ area: a.id, ledge });
      return ledge;
    });
    this.lifts = gather(a => a.lifts, (l, a) => new Lift([(l.a[0] + a.x) * TILE, l.a[1] * TILE], [(l.b[0] + a.x) * TILE, l.b[1] * TILE], l.w * TILE, l.speed ?? 70, l.pause ?? 700, l.phase ?? 0));
    this.crumbles = gather(a => a.crumbles, ([x, y, w], a) => new Crumble((x + a.x) * TILE, y * TILE, w * TILE));
    this.ledges = [...still, ...this.crumbles, ...this.lifts];
    this.water = gather(a => a.water, (b, a) => px(shift(b, a)));
    // A little smaller than they look, so brushing past the points is forgiven.
    this.spikes = gather(a => a.spikes, (b, a) => { const r = px(shift(b, a)); return { x: r.x + 6, y: r.y + 10, w: r.w - 12, h: r.h - 10 }; });
    this.jets = gather(a => a.jets, (j, a) => {
      const jet: Jet = { ...px(shift(j.box, a)), on: j.on, off: j.off, phase: j.phase ?? 0, kind: j.kind, from: j.from };
      if (j.sham) this.shams.push({ area: a.id, jet });
      return jet;
    });
    this.crates = gather(a => a.crates, ([x, y, scrap], a, id) => ({ id: `crate:${id}`, x: (x + a.x) * TILE, y: y * TILE, scrap: scrap ?? 3, broken: taken.has(`crate:${id}`) }));
    this.loot = gather(a => a.scrap, ([x, y, amount], a, id) => ({ id: `loot:${id}`, x: (x + a.x) * TILE, y: y * TILE, amount, taken: taken.has(`loot:${id}`) }));
    this.cracked = gather(a => a.cracked, (b, a, id) => ({ id: `wall:${id}`, box: shift(b, a), rect: px(shift(b, a)), hits: taken.has(`wall:${id}`) ? CRACKED_HITS : 0 }));
    for (const c of this.cracked) this.grid.fill(c.box, c.hits < CRACKED_HITS);
    this.gear = gather(a => a.gear, ([id, x, y], a) => ({ id, x: (x + a.x) * TILE, y: y * TILE, taken: taken.has(`gear:${id}`) }));
    for (const { area } of this.shams) if (taken.has(`boss:${area}`)) this.unmask(area);
  }

  /** The boss of an area has woken. Whatever it pretended to be is gone, and what lay on it falls to the floor. */
  unmask(area: string) {
    for (const { area: a, ledge: l, jet } of this.shams) {
      if (a !== area) continue;
      if (jet) jet.broken = true;
      if (!l?.on) continue;
      l.on = false;
      for (const o of this.loot) if (o.x > l.x && o.x < l.x + l.w && o.y <= l.y && o.y > l.y - 2 * TILE)
        for (o.y = Math.ceil(o.y / TILE) * TILE; !this.grid.solid(o.x, o.y + 1) && o.y < this.grid.bottom * TILE;) o.y += TILE;
    }
  }

  /** Move the platforms. Call before the bodies move, so riders go along. */
  step(dt: number, hero: Body) {
    this.clock += dt;
    for (const l of this.lifts) l.step(this.clock);
    for (const c of this.crumbles) c.step(dt, hero.ledge === c);
  }

  /** 0 = off, 1 = about to start, 2 = on. */
  jet(j: Jet, clock = this.clock) {
    if (j.broken) return 0;
    const t = (clock + j.phase * (j.on + j.off)) % (j.on + j.off);
    return t < j.off - WARN ? 0 : t < j.off ? 1 : 2;
  }
  burns(r: Rect, clock = this.clock) { return this.jets.find(j => this.jet(j, clock) === 2 && hits(r, j)); }
  /** Water needs the hero's legs in it; spikes only a touch. */
  drowns(r: Rect) { return this.water.some(w => r.x < w.x + w.w && r.x + r.w > w.x && r.y + 20 < w.y + w.h && r.y + r.h > w.y); }
  spiked(r: Rect) { return this.spikes.some(s => hits(r, s)); }

  /** What the planner needs to know. */
  get env(): Env {
    const lifts = new Set<Ledge>(this.lifts);
    return { grid: this.grid, ledges: this.ledges.filter(l => !lifts.has(l)), lifts: this.lifts, deadly: r => this.drowns(r) || this.spiked(r), burns: (r, clock) => !!this.burns(r, clock), walls: this.cracked.map(c => c.rect) };
  }
}
