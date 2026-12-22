// Works out where the hero can go by trying moves with the real movement code.
// Used by the level checker and the automated player. Not part of the website.
import { STEP, type Grid, type Ledge, type Lift } from './body';
import { HERO, Mover, type Pad } from './mover';
import { TILE, hits, type Rect } from './geom';
import type { Action } from './controls';

export interface Env {
  grid: Grid;
  ledges: readonly Ledge[];    // everything except lifts
  lifts: readonly Lift[];
  deadly: (r: Rect) => boolean; // water and spikes
  /** Extra danger that depends on the time, such as steam. */
  burns?: (r: Rect, clock: number) => boolean;
  /** Where breakable walls stand, so that ways through them can be told apart. */
  walls?: readonly Rect[];
}
/** A move, as button presses over time. Times are in steps (1/60 s). */
export interface Move {
  dir: -1 | 0 | 1;
  jump: number;   // when to press jump, or -1
  hold: number;   // how long to hold it
  dodge: number;  // when to dodge, or -1
  turn: number;   // when to change direction to `then`, or -1
  then: -1 | 0 | 1;
  drop?: boolean; // hold Down first, to fall through a platform
  steps?: number; // walk for this long and stop
}
export interface Spot { x: number; y: number; wall: number; dodges: number; lift: boolean; id: number; out: { to: Spot; move: Move; time: number; /** Passes through a breakable wall. */ wall: boolean }[] }

/** Buttons driven by a Move. */
export class Script implements Pad {
  axis = 0;
  held = { jump: false, down: false };
  private pressed = new Set<Action>();
  private readonly move: Move;
  constructor(move: Move) { this.move = move; this.set(0); }
  set(t: number) {
    const m = this.move;
    this.axis = m.steps !== undefined && t >= m.steps ? 0 : m.turn >= 0 && t >= m.turn ? m.then : m.dir;
    this.held.down = !!m.drop && t < 4;
    this.held.jump = m.jump >= 0 && t >= m.jump && t < m.jump + m.hold;
    if (t === m.jump) this.pressed.add('jump');
    if (t === m.dodge) this.pressed.add('dodge');
  }
  rest() { this.axis = 0; this.held.jump = this.held.down = false; this.pressed.clear(); }
  take(a: Action) { return this.pressed.delete(a); }
}

const M = (dir: Move['dir'], o: Partial<Move> = {}): Move => ({ dir, jump: -1, hold: 0, dodge: -1, turn: -1, then: 0, ...o });
const STAND: Move[] = [], LEAP: Move[] = [];
for (const d of [1, -1] as const) {
  STAND.push(M(d, { steps: 5 }), M(d, { steps: 1 }), M(d), M(d, { turn: 14 }), M(d, { turn: 14, then: -d as 1 | -1 }), M(d, { drop: true }), M(d, { dodge: 0 }));
  for (const run of [0, 9]) for (const hold of [2, 45]) {
    for (const dodge of [-1, 16, 28, 40]) LEAP.push(M(d, { jump: run, hold, dodge: dodge < 0 ? -1 : run + dodge }));
    for (const turn of [10, 22]) LEAP.push(M(d, { jump: run, hold, turn: run + turn }));
    LEAP.push(M(d, { jump: run, hold, turn: run + 16, then: -d as 1 | -1 }));
  }
  LEAP.push(M(0, { jump: 0, hold: 45, turn: 14, then: d }), M(0, { jump: 0, hold: 45, turn: 24, then: d }));
}
STAND.push(M(0, { drop: true }));
/** Off a wall on side w: away, away with a dodge, or back to the same wall. */
const wallMoves = (w: number): Move[] => {
  const away = -w as 1 | -1, back = w as 1 | -1;
  return [M(away, { jump: 0, hold: 45 }), M(away, { jump: 0, hold: 45, dodge: 20 }), M(back, { jump: 0, hold: 45 }), M(away, { jump: 0, hold: 2 }), M(back, { jump: 0, hold: 45, dodge: 26 }), M(away, { turn: 200 })];
};

export interface Landing { x: number; y: number; wall: number; dodges: number; ledge: Ledge | null; /** Set when it ends on a lift and `clock` was given. */ lift?: Lift; steps: number; vx: number }
/**
 * Play a move out from a standing start (or from a wall) and say where it ends.
 * With `clock`, lifts are where they really will be; without, `ledges` must already hold still copies of them.
 */
export function tryMove(env: Env, ledges: readonly Ledge[], from: { x: number; y: number; wall: number; dodges: number }, move: Move, clock = -1, onWall?: (l: Landing) => void, onStep?: (hero: Rect) => void): Landing | null {
  const pad = new Script(move), m = new Mover(env.grid, pad, from.x, from.y), b = m.body;
  const live = clock >= 0, moving = live ? env.lifts.map(l => { const [x, y] = l.where(clock); return { lift: l, x, y, w: l.w, dx: 0, dy: 0, on: true, still: false }; }) : [];
  // Only the platforms nearby: checking every one in the world on every step is slow.
  let middle = from.x;
  const nearby = () => [...ledges.filter(l => l.x < middle + 480 && l.x + l.w > middle - 480), ...moving];
  let all: Ledge[] = nearby();
  if (from.wall) m.hang(from.wall, from.dodges);
  else { b.vy = 1; b.step(env.grid, all, STEP); if (!b.down) return null; }
  let air = 0, free = false;
  for (let i = 0; i < 420; i++) {
    if (free) pad.rest(); else pad.set(i);
    m.update(STEP);
    for (const l of moving) { const [x, y] = l.lift.where(clock + (i + 1) * STEP); l.dx = x - l.x; l.dy = y - l.y; l.x = x; l.y = y; }
    if (Math.abs(b.cx - middle) > 440) { middle = b.cx; all = nearby(); }
    b.step(env.grid, all, STEP);
    const r = { x: b.x, y: b.y, w: HERO.w, h: HERO.h };
    if (b.y > env.grid.bottom * TILE + 100) return null;
    if (env.deadly(r)) return null;
    onStep?.(r);
    if (live && env.burns?.(r, clock + (i + 1) * STEP)) return null;
    air = b.down ? 0 : air + 1;
    const spot = (): Landing => ({ x: b.cx, y: b.feet, wall: 0, dodges: m.dodges, ledge: b.ledge, lift: moving.find(l => l === b.ledge)?.lift, steps: i + 1, vx: b.vx });
    if (onWall && air > 5 && b.vy > -200) { const w = m.wall(); if (w) onWall({ ...spot(), wall: w }); }
    const done = move.steps !== undefined ? i >= move.steps : i > Math.max(move.jump, move.dodge) + 2;
    if (b.down && (free || done || (i > 40 && Math.abs(b.vx) < 1))) {
      free = true;
      if (Math.abs(b.vx) < 2 && m.state === 'move') return spot();
    }
  }
  return null;
}

/** Every spot reachable from a start, with the moves between them. */
export class Atlas {
  readonly spots = new Map<string, Spot>();
  /** Platforms as the search sees them: lifts are replaced by still copies along their path. */
  readonly ledges: Ledge[];
  private readonly copies = new Map<Ledge, Lift>();
  readonly env: Env;
  private readonly allowed: (m: Move) => boolean;
  /** `allowed` can rule out some moves, to see what is possible without them. */
  constructor(env: Env, allowed: (m: Move) => boolean = () => true) {
    this.env = env; this.allowed = allowed;
    this.ledges = [...env.ledges];
    for (const l of env.lifts) for (const k of [0, 0.25, 0.5, 0.75, 1]) {
      const copy = { x: l.ax + (l.bx - l.ax) * k, y: l.ay + (l.by - l.ay) * k, w: l.w, dx: 0, dy: 0, on: true, still: false };
      this.ledges.push(copy); this.copies.set(copy, l);
    }
  }
  private key(l: { x: number; y: number; wall: number; dodges: number }) {
    return l.wall ? `w${l.wall},${Math.round(l.x / 8)},${Math.round(l.y / 16)},${l.dodges}` : `${Math.round(l.x / 8)},${Math.round(l.y)}`;
  }
  explore(x: number, y: number) {
    const queue: Spot[] = [];
    const visit = (l: { x: number; y: number; wall: number; dodges: number; ledge: Ledge | null }) => {
      const k = this.key(l);
      let s = this.spots.get(k);
      if (!s) { this.spots.set(k, s = { x: l.x, y: l.y, wall: l.wall, dodges: l.wall ? l.dodges : 1, lift: !!l.ledge && this.copies.has(l.ledge), id: this.spots.size, out: [] }); queue.push(s); }
      return s;
    };
    this.into = [];
    const first = visit({ x, y, wall: 0, dodges: 1, ledge: null });
    for (let i = 0; i < queue.length; i++) {
      const s = queue[i];
      let wall = false;
      const link = (to: Spot, move: Move, steps: number) => { if (to !== s) s.out.push({ to, move, time: steps, wall }); };
      const watch = this.env.walls?.length ? (r: Rect) => { wall ||= this.env.walls!.some(w => hits(r, w)); } : undefined;
      const moves = s.wall ? wallMoves(s.wall) : Math.round(s.x / 8) % 2 ? STAND : [...STAND, ...LEAP];
      for (const move of moves) if (this.allowed(move)) {
        const seen = new Set<string>(); wall = false;
        const end = tryMove(this.env, this.ledges, s, move, -1, w => { const k = this.key(w); if (!seen.has(k)) { seen.add(k); link(visit(w), move, w.steps); } }, watch);
        if (end) link(visit(end), move, end.steps);
      }
      // Riding: every still copy of the same lift is one trip away from the others.
      wall = false;
      if (s.lift) for (const [c, l] of this.copies) if (c.y !== s.y || c.x > s.x || c.x + c.w < s.x) {
        const here = [...this.copies].find(([o, ol]) => ol === l && Math.abs(o.y - s.y) < 1 && s.x > o.x - 12 && s.x < o.x + o.w + 12);
        if (here) link(visit({ x: s.x + c.x - here[0].x, y: c.y, wall: 0, dodges: 1, ledge: c }), M(0, { steps: 1 }), 60);
      }
    }
    return first;
  }
  /**
   * Travel time in steps from every spot to the nearest spot accepted by `goal`. Spots that cannot get there are missing.
   * With `closed`, breakable walls are in the way.
   */
  costs(goal: (s: Spot) => boolean, closed = false) {
    const into = this.arrivals(closed);
    const cost = new Map<Spot, number>(), buckets: Spot[][] = [];
    const put = (s: Spot, c: number) => { if (c < (cost.get(s) ?? Infinity)) { cost.set(s, c); (buckets[c] ??= []).push(s); } };
    for (const s of this.spots.values()) if (goal(s)) put(s, 0);
    for (let c = 0; c < buckets.length; c++) for (const s of buckets[c] ?? []) if (cost.get(s) === c) for (const e of into.get(s) ?? []) put(e.from, c + e.time);
    return cost;
  }
  /** The quickest move from each spot to its neighbours, sorted by where they end. Worked out once, after exploring. */
  private into: Map<Spot, { from: Spot; time: number }[]>[] = [];
  private arrivals(closed: boolean) {
    if (this.into[+closed]) return this.into[+closed];
    const into = this.into[+closed] = new Map<Spot, { from: Spot; time: number }[]>();
    for (const from of this.spots.values()) {
      const quickest = new Map<Spot, number>();
      for (const o of from.out) if (!(closed && o.wall) && o.time < (quickest.get(o.to) ?? Infinity)) quickest.set(o.to, o.time);
      for (const [to, time] of quickest) { let list = into.get(to); if (!list) into.set(to, list = []); list.push({ from, time }); }
    }
    return into;
  }
  find(l: { x: number; y: number; wall: number; dodges: number }) { return this.spots.get(this.key(l)); }
}
export const allMoves = (wall: number) => wall ? wallMoves(wall) : [...STAND, ...LEAP];
