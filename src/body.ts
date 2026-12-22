// How everything moves. The game and the level checker share this file, so the checker's jumps are the real jumps.
import { TILE, clamp, type Box } from './geom';

/** The simulation always advances in steps of 1/60 s, whatever the screen's refresh rate. */
export const STEP = 1000 / 60;

/** Which tiles are solid. Beyond the left and right ends of the world everything is; above and below nothing is. */
export class Grid {
  readonly w: number; readonly top: number; readonly bottom: number; // in tiles
  private readonly cells: Uint8Array;
  constructor(w: number, top: number, bottom: number) {
    this.w = w; this.top = top; this.bottom = bottom;
    this.cells = new Uint8Array(w * (bottom - top));
  }
  at(x: number, y: number) {
    if (x < 0 || x >= this.w) return true;
    return y >= this.top && y < this.bottom && this.cells[(y - this.top) * this.w + x] === 1;
  }
  fill([x, y, w, h]: Box, on = true) {
    for (let j = Math.max(y, this.top); j < Math.min(y + h, this.bottom); j++)
      for (let i = Math.max(x, 0); i < Math.min(x + w, this.w); i++) this.cells[(j - this.top) * this.w + i] = on ? 1 : 0;
  }
  solid(x: number, y: number) { return this.at(Math.floor(x / TILE), Math.floor(y / TILE)); }
}

/** A thin platform, in px: solid from above only. `dx`, `dy` is how far it moved this step. */
export interface Ledge { x: number; y: number; w: number; dx: number; dy: number; on: boolean; still: boolean }

const TOUCH = 0.5; // px of slack when deciding whether feet rest on something

/** A moving box. */
export class Body {
  x: number; y: number; // top left
  readonly w: number; readonly h: number;
  vx = 0;
  vy = 0;
  down = false;               // standing on something
  ledge: Ledge | null = null; // the platform it stands on, if any
  carry = 0;                  // sideways speed from a moving platform, kept through a jump
  lift = 0;                   // up or down speed of the platform it stands on
  drop = 0;                   // ms left of ignoring platforms
  constructor(x: number, y: number, w: number, h: number) { this.x = x; this.y = y; this.w = w; this.h = h; }
  get cx() { return this.x + this.w / 2; }
  get cy() { return this.y + this.h / 2; }
  get feet() { return this.y + this.h; }
  /** Put it somewhere (by its middle), at rest. */
  place(cx: number, cy: number) {
    this.x = cx - this.w / 2; this.y = cy - this.h / 2;
    this.vx = this.vy = this.carry = this.lift = this.drop = 0;
    this.down = false; this.ledge = null;
  }

  step(grid: Grid, ledges: readonly Ledge[], dt: number) {
    const s = dt / 1000, ledge = this.ledge, riding = !!ledge?.on && this.vy >= 0;
    this.drop -= dt;
    if (riding) {
      this.y = ledge!.y - this.h;
      this.slide(grid, ledge!.dx);
      this.carry = ledge!.dx / s;
    } else if (this.down && !ledge) this.carry = 0;
    this.lift = riding ? ledge!.dy / s : 0;
    if (this.slide(grid, (this.vx + (riding ? 0 : this.carry)) * s)) this.vx = this.carry = 0;

    const before = this.feet;
    this.y += this.vy * s;
    this.down = false; this.ledge = null;
    const x0 = Math.floor(this.x / TILE), x1 = Math.floor((this.x + this.w - 0.001) / TILE);
    if (this.vy < 0) {
      const row = Math.floor(this.y / TILE);
      for (let x = x0; x <= x1; x++) if (grid.at(x, row)) { this.y = (row + 1) * TILE; this.vy = 0; break; }
      return;
    }
    let floor = Infinity;
    const row = Math.floor((this.feet + TOUCH) / TILE);
    if (before <= row * TILE + TOUCH) for (let x = x0; x <= x1; x++) if (grid.at(x, row)) floor = row * TILE;
    if (this.drop <= 0) for (const l of ledges)
      if (l.on && l.y < floor && this.x + this.w > l.x && this.x < l.x + l.w && before <= l.y - l.dy + TOUCH && this.feet + TOUCH >= l.y) { floor = l.y; this.ledge = l; }
    if (floor < Infinity) { this.y = floor - this.h; this.vy = 0; this.down = true; }
  }

  /** Move sideways up to the first wall. True if it hit one. */
  private slide(grid: Grid, dx: number) {
    if (!dx) return false;
    this.x += dx;
    const col = Math.floor((dx > 0 ? this.x + this.w - 0.001 : this.x) / TILE);
    const y1 = Math.floor((this.feet - 0.001) / TILE);
    for (let y = Math.floor(this.y / TILE); y <= y1; y++) if (grid.at(col, y)) {
      this.x = dx > 0 ? col * TILE - this.w : (col + 1) * TILE;
      return true;
    }
    return false;
  }
}

/** A platform that moves back and forth between two points, resting at each end. */
export class Lift implements Ledge {
  dx = 0; dy = 0; on = true; still = false;
  x: number; y: number;
  readonly ax: number; readonly ay: number; readonly bx: number; readonly by: number; readonly w: number;
  private readonly travel: number; private readonly pause: number; private readonly phase: number;
  /** From a to b at `speed` px/s. `pause` is ms at each end; `phase` (0..1) shifts its place in the cycle. */
  constructor([ax, ay]: [number, number], [bx, by]: [number, number], w: number, speed: number, pause: number, phase: number) {
    this.ax = ax; this.ay = ay; this.bx = bx; this.by = by; this.w = w;
    this.travel = Math.hypot(bx - ax, by - ay) / speed * 1000;
    this.pause = pause; this.phase = phase;
    [this.x, this.y] = this.where(0);
  }
  get period() { return 2 * (this.travel + this.pause); }
  /** Position at a moment in time, so any phase can be asked for. */
  where(clock: number): [number, number] {
    const t = (clock + this.phase * this.period) % this.period, half = this.travel + this.pause;
    const one = clamp(((t % half) - this.pause) / this.travel, 0, 1), k = t < half ? one : 1 - one;
    const e = k * k * (3 - 2 * k); // ease in and out, so riders are never jerked
    return [this.ax + (this.bx - this.ax) * e, this.ay + (this.by - this.ay) * e];
  }
  step(clock: number) {
    const [x, y] = this.where(clock);
    this.dx = x - this.x; this.dy = y - this.y;
    this.x = x; this.y = y;
  }
}

/** A platform that shakes when stood on, drops away, and comes back. */
export class Crumble implements Ledge {
  dx = 0; dy = 0; on = true; still = false;
  t = -1; // ms since first stood on, or -1 while whole
  static readonly HOLD = 600;
  static readonly GONE = 3000;
  readonly x: number; readonly y: number; readonly w: number;
  constructor(x: number, y: number, w: number) { this.x = x; this.y = y; this.w = w; }
  step(dt: number, ridden: boolean) {
    if (this.t < 0) { if (ridden) this.t = 0; return; }
    this.t += dt;
    this.on = this.t < Crumble.HOLD;
    if (this.t > Crumble.HOLD + Crumble.GONE) { this.t = -1; this.on = true; }
  }
}
