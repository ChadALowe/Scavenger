// Steers the hero along the planner's routes, pressing the same buttons a player would. For automated tests only.
import { STEP, type Lift } from './body';
import { controls, type Action } from './controls';
import { Atlas, Script, allMoves, tryMove, type Env, type Landing, type Move, type Spot } from './planner';
import type { Player } from './player';
import type { World } from './world';

const walk = (dir: number, steps: number): Move => ({ dir: dir as 1 | -1, jump: -1, hold: 0, dodge: -1, turn: -1, then: 0, steps });
const flat = (from: Spot, e: { to: Spot; move: Move }) => !from.wall && !e.to.wall && !from.lift && !e.to.lift && e.move.jump < 0 && e.move.dodge < 0 && !e.move.drop && Math.abs(e.to.y - from.y) < 1;

export class Pilot {
  readonly atlas: Atlas;
  private readonly env: Env;
  private run: { move: Move; script: Script; t: number; free: boolean; until: number; to?: Spot } | null = null;
  /** Steps spent waiting for a lift, for steam, or because no move works. */
  waited = 0;
  private seen = Infinity; // the best way off this lift so far
  constructor(private world: World, map: World, start: { x: number; y: number }, known?: Atlas) {
    this.atlas = known ?? new Atlas(map.env); // may be a world with every cracked wall already open
    if (!known) this.atlas.explore(start.x, start.y);
    this.env = world.env;
  }
  costs(goal: (s: Spot) => boolean, closed = false) { return this.atlas.costs(goal, closed); }
  /** The planner's spot for a place on the ground. */
  spot(x: number, y: number, lift?: Lift | null): Spot | undefined {
    let best: Spot | undefined, d = 14;
    for (const s of this.near(x)) {
      if (s.wall || (lift ? !s.lift : Math.abs(s.y - y) > 3)) continue;
      const far = Math.abs(s.x - x) + (lift ? Math.abs(s.y - y) * 0.02 : 0);
      if (far < d) { d = far; best = s; }
    }
    return best;
  }
  private columns?: Map<number, Spot[]>;
  private near(x: number) {
    if (!this.columns) { this.columns = new Map(); for (const s of this.atlas.spots.values()) { const k = Math.floor(s.x / 32); let l = this.columns.get(k); if (!l) this.columns.set(k, l = []); l.push(s); } }
    const k = Math.floor(x / 32);
    return [k - 1, k, k + 1].flatMap(i => this.columns!.get(i) ?? []);
  }
  /** Everything to stand on except lifts. */
  private get still() { return this.world.ledges.filter(l => !this.world.lifts.includes(l as Lift)); }
  stop() { this.run = null; }
  get busy() { return !!this.run; }

  /** Buttons for this step, to get to wherever `cost` is lowest. */
  steer(p: Player, cost: Map<Spot, number>): Set<Action> {
    const keys = new Set<Action>(), b = p.body;
    if (p.grounded) this.hops = [];
    if (this.run && (p.state === 'hurt' || p.state === 'dead')) this.run = null;
    if (this.run) {
      const { run } = this;
      run.t++;
      // Touching a wall on the way up a shaft: carry on from there.
      if (run.until && run.t >= run.until && !p.grounded) { const w = p.wall(); if (w && this.jumpOff(p, w, cost)) return this.press(keys); if (run.t > run.until + 14) run.until = 0; }
      const done = run.move.steps !== undefined ? run.t > run.move.steps : run.t > Math.max(run.move.jump, run.move.dodge) + 2;
      if (p.grounded && run.t > 1 && (run.free || done || (run.t > 41 && Math.abs(b.vx) < 1))) {
        run.free = true;
        if (Math.abs(b.vx) < 2 && p.state === 'move') this.run = null;
      }
      if (this.run) return this.press(keys);
    }
    if (!p.grounded) { // knocked off course: grab a wall if that helps, else come down
      const w = p.wall();
      if (w && b.vy > -60 && this.jumpOff(p, w, cost)) return this.press(keys);
      return keys;
    }
    if (Math.abs(b.vx) > 2 || p.state !== 'move') return keys;
    this.choose(p, cost);
    return this.press(keys);
  }

  private press(keys: Set<Action>) {
    const { run } = this;
    if (!run) return keys;
    if (run.free || run.t < 0) return keys;
    run.script.set(run.t);
    if (run.script.axis > 0) keys.add('right'); else if (run.script.axis < 0) keys.add('left');
    if (run.script.held.jump || run.t === run.move.jump) keys.add('jump');
    if (run.script.held.down) keys.add('down');
    if (run.t === run.move.dodge) keys.add('dodge');
    return keys;
  }
  // A button that is still down has to be let go for a step before it can be pressed again.
  private go(move: Move, until = 0, to?: Spot) { this.run = { move, script: new Script(move), t: move.jump === 0 && controls.held.jump ? -1 : 0, free: false, until, to }; this.waited = 0; this.seen = Infinity; }

  /** Wall spots jumped from since the hero last stood on the ground. */
  private hops: Spot[] = [];
  private jumpOff(p: Player, wall: number, cost: Map<Spot, number>) {
    if (this.hops.length > 20) return false; // getting nowhere: let go, and fall
    const from = { x: p.cx, y: p.body.feet, wall, dodges: p.dodges }, left = this.left(cost);
    const hold = (l: { x: number; y: number; wall: number; dodges: number }) => this.atlas.find(l) ?? this.near(l.x).filter(o => o.wall === l.wall && Math.abs(o.x - l.x) < 10 && Math.abs(o.y - l.y) < 40).sort((a, b) => Math.abs(a.y - l.y) - Math.abs(b.y - l.y))[0];
    let best: { move: Move; until: number; value: number } | null = null;
    const offer = (move: Move, until: number, value: number) => { if (value < (best?.value ?? Infinity)) best = { move, until, value }; };
    for (const move of allMoves(wall)) if (move.jump === 0) {
      const end = tryMove(this.env, this.still, from, move, this.world.clock, w => offer(move, w.steps, w.steps + left(hold(w))));
      if (end) offer(move, 0, this.landed(end, this.world.clock, cost));
    }
    const found = best as { move: Move; until: number; value: number } | null, s = hold(from), hoped = this.run?.to ?? s;
    if (!found) return false;
    if (s) this.hops.push(s);
    const lost = found.value - left(hoped); // the wall was not as good as the plan said
    if (hoped && lost > 30 && lost < Infinity) this.blame(cost, hoped, lost);
    if (this.hops.length > 20) for (const h of this.hops) this.blame(cost, h, 200);
    this.go(found.move, found.until);
    return true;
  }

  /** How much worse a spot turned out than the plan said, per goal. Keeps the hero from trying the same thing forever. */
  private readonly worse = new WeakMap<Map<Spot, number>, Map<Spot, number>>();

  private blame(cost: Map<Spot, number>, s: Spot, extra: number) {
    let m = this.worse.get(cost);
    if (!m) this.worse.set(cost, m = new Map());
    m.set(s, (m.get(s) ?? 0) + extra);
  }
  private left(cost: Map<Spot, number>) { return (q: Spot | undefined) => (q && cost.has(q) ? cost.get(q)! + (this.worse.get(cost)?.get(q) ?? 0) : Infinity); }

  private choose(p: Player, cost: Map<Spot, number>) {
    const { ledge } = p.body, lift = ledge && this.world.lifts.find(l => l === ledge) || null, clock = this.world.clock;
    const from = { x: p.cx, y: p.body.feet, wall: 0, dodges: 1 }, s = this.spot(p.cx, p.body.feet, lift);
    const left = this.left(cost), here = lift ? this.liftCost(lift, cost, p.cx - lift.x) : left(s);
    this.waited++;
    if (s && cost.get(s) === 0) return;

    let best: { move: Move; until: number; value: number; to?: Spot } | null = null;
    /** What a move would really lead to from exactly here, right now. */
    const weigh = (move: Move, to?: Spot) => {
      let hung = 0;
      const end = tryMove(this.env, this.still, from, move, clock, to?.wall ? w => { if (!hung && w.wall === to.wall && Math.abs(w.y - to.y) < 40) hung = w.steps; } : undefined);
      const value = hung ? hung + left(to) : end ? this.landed(end, clock, cost) : Infinity;
      if (lift && end?.lift === lift && value > here - 4) return end; // no shuffling about on a lift
      if (value < (best?.value ?? Infinity)) best = { move, until: hung, value, to: hung ? to : undefined };
      return end;
    };
    if (s && !lift) {
      const rank = (list: Spot['out']) => list.filter(e => cost.has(e.to)).sort((a, b) => a.time + left(a.to) - b.time - left(b.to));
      const ways = rank(s.out), first = ways.find(e => flat(s, e));
      if (first && first === ways[0]) {
        // A stretch of plain walking: do it in one go, as far as it stays on the ground and out of steam.
        const dir = Math.sign(first.to.x - s.x) || first.move.dir;
        let end = first.to;
        for (let i = 0; i < 40; i++) {
          const n = rank(end.out)[0];
          if (!n || !flat(end, n) || Math.sign(n.to.x - end.x) !== dir || Math.abs(n.to.x - from.x) > 300) break;
          end = n.to;
        }
        const far = Math.abs(end.x - from.x);
        for (let n = far < 14 ? Math.max(1, Math.round(far / 3)) : Math.round((far - 8) / 190 * 60) + 3; n > 0; n -= n > 12 ? 4 : 1) {
          const stop = weigh(walk(dir, n));
          if (stop && Math.abs(stop.y - from.y) < 1) break;
        }
      }
      const seen = new Set<Move>();
      for (const e of ways) { if (seen.size >= 12) break; if (!seen.has(e.move)) { seen.add(e.move); weigh(e.move, e.to); } }
    }
    // On a lift, or nothing planned works from exactly here: look at every move now and then.
    if (lift ? this.waited % 5 === 0 : !best && this.waited % 20 === 0) for (const move of allMoves(0)) weigh(move);
    const found = best as { move: Move; until: number; value: number; to?: Spot } | null;
    // Often it is better to wait: a lift may come or go further, steam may stop.
    // On a lift, watch one whole trip first; then take the best chance seen when it comes round again.
    if (found && lift) this.seen = Math.min(this.seen, found.value);
    if (!found || (lift ? found.value > here + 12 && (this.waited < lift.period / 16 || found.value > this.seen + 10) && this.waited < lift.period / 5 : found.value > here + 40 && this.waited < 240)) return;
    if (s && !lift && found.value > here) this.blame(cost, s, found.value - here);
    this.go(found.move, found.until, found.to);
  }
  /** The best that can be reached from somewhere along a lift's path, standing `at` px from its left end. */
  private liftCost(l: Lift, cost: Map<Spot, number>, at: number) {
    const left = this.left(cost);
    let best = Infinity;
    for (const k of [0, 0.25, 0.5, 0.75, 1]) {
      const x = l.ax + (l.bx - l.ax) * k + at, y = l.ay + (l.by - l.ay) * k;
      for (const s of this.near(x)) if (s.lift && !s.wall && Math.abs(s.y - y) < 3 && Math.abs(s.x - x) < 12) best = Math.min(best, left(s) + Math.abs(s.x - x) / 3);
    }
    return best;
  }
  /** The same for a landing, where the lift has moved on in the meantime. */
  private landed(end: Landing, clock: number, cost: Map<Spot, number>) {
    return end.steps + (end.lift ? this.liftCost(end.lift, cost, end.x - end.lift.where(clock + end.steps * STEP)[0]) : this.left(cost)(this.spot(end.x, end.y)));
  }
}
