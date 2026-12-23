// The hero's movement: running, jumping, wall jumps and dodging. No drawing or fighting in here, so the level
// checker and the automated player can use exactly the same code.
import { Body, type Grid } from './body';
import { T } from './tuning';
import { approach } from './geom';
import type { Action } from './controls';

export const HERO = { w: 24, h: 60 };
export type State = 'move' | 'attack' | 'dodge' | 'plunge' | 'mend' | 'hurt' | 'dead';
/** Where button presses come from: the real controls, or a plan being tried out. */
export interface Pad { axis: number; held: { jump: boolean; down: boolean }; take(a: Action, window: number): boolean }

export class Mover {
  readonly body: Body;
  facing = 1;
  state: State = 'move';
  t = 0; // ms spent in the current state
  sliding = false;
  protected coyote = 0;
  private wallLock = 0;
  private wallCoyote = 0;
  private wallSide = 0;
  protected jumping = false;
  protected dodgesLeft = 1; // before touching the ground again
  protected dodgeCd = 0;

  protected readonly grid: Grid;
  protected readonly pad: Pad;

  constructor(grid: Grid, pad: Pad, cx: number, floor: number) {
    this.grid = grid; this.pad = pad;
    this.body = new Body(cx - HERO.w / 2, floor - HERO.h, HERO.w, HERO.h);
  }
  get cx() { return this.body.cx; }
  get cy() { return this.body.cy; }
  get grounded() { return this.body.down; }
  get dodges() { return this.dodgesLeft; }
  /** Start from a wall instead of the ground, for planning. */
  hang(side: number, dodges: number) { this.wallCoyote = T.coyote; this.wallSide = side; this.coyote = 0; this.dodgesLeft = dodges; }

  // Moments that need sound or dust. The hero fills these in.
  protected onJump(_wallSide: number) {}
  protected onDodge() {}

  protected set(state: State) { this.state = state; this.t = 0; }
  protected unlock() { this.jumping = false; this.wallLock = 0; }

  /** One step of plain movement. */
  update(dt: number) {
    this.timers(dt);
    if (this.state === 'dodge') this.dodge();
    else { this.move(dt); this.tryDodge(); }
    if (this.state !== 'dodge') this.fall(dt);
  }

  protected timers(dt: number) {
    this.t += dt;
    this.dodgeCd -= dt; this.wallLock -= dt; this.wallCoyote -= dt;
    this.coyote = this.grounded ? T.coyote : this.coyote - dt;
    this.sliding = false;
    if (this.grounded) {
      this.dodgesLeft = 1;
      if (this.body.vy >= 0) this.jumping = false;
    }
  }

  protected fall(dt: number) {
    const b = this.body;
    // Letting go of jump early gives a shorter hop.
    if (this.jumping && b.vy < 0 && !this.pad.held.jump) { b.vy *= T.jumpCut; this.jumping = false; }
    b.vy += T.gravity * (b.vy > 0 ? T.fallMultiplier : 1) * dt / 1000;
    b.vy = Math.min(b.vy, this.sliding ? T.wallSlide : T.maxFall);
  }

  protected steer(dt: number, scale = 1) {
    if (this.wallLock > 0) return;
    const b = this.body, axis = this.pad.axis;
    const accel = !this.grounded ? T.airAccel : axis && axis * b.vx >= 0 ? T.groundAccel : T.groundStop;
    b.vx = approach(b.vx, axis * T.runSpeed * scale, accel * dt / 1000);
  }

  protected move(dt: number) {
    const b = this.body, axis = this.pad.axis;
    if (axis && this.wallLock <= 0) this.facing = axis;
    this.steer(dt);
    if (this.pad.held.down && b.ledge) b.drop = 200;

    const side = this.grounded ? 0 : this.wall();
    if (side) { this.wallCoyote = T.coyote; this.wallSide = side; }
    this.sliding = !!side && axis === side && b.vy > 0;
    this.tryJump();
  }

  /** Which side has a wall within reach: -1, 1 or 0. */
  wall() {
    for (const side of [-1, 1]) {
      const x = side > 0 ? this.body.x + HERO.w + 3 : this.body.x - 3;
      if (this.grid.solid(x, this.cy - 16) && this.grid.solid(x, this.cy + 16)) return side;
    }
    return 0;
  }

  /** `early`: ms ago that the button may have been pressed, when the hero could not jump until now. */
  protected tryJump(early = 0) {
    const b = this.body, since = Math.max(T.jumpBuffer, early);
    if (this.coyote > 0) {
      if (!this.pad.take('jump', since)) return false;
      b.vy = -T.jumpSpeed + Math.min(0, b.lift); // a rising platform throws you a little higher
      this.onJump(0);
    } else if (this.wallCoyote > 0) {
      if (!this.pad.take('jump', since)) return false;
      b.vy = -T.wallJumpY;
      b.vx = -this.wallSide * T.wallJumpX;
      this.facing = -this.wallSide;
      this.wallLock = T.wallLock;
      this.onJump(this.wallSide);
    } else return false;
    this.coyote = this.wallCoyote = 0;
    this.jumping = true;
    return true;
  }

  protected tryDodge(early = 130) {
    if (this.dodgeCd > 0 || (!this.grounded && this.dodgesLeft <= 0) || !this.pad.take('dodge', early)) return false;
    if (this.pad.axis) this.facing = this.pad.axis;
    if (!this.grounded) this.dodgesLeft--;
    this.unlock();
    this.set('dodge');
    this.onDodge();
    return true;
  }

  protected dodge() {
    const b = this.body;
    b.vx = this.facing * T.dodgeSpeed; b.vy = 0;
    // A jump cuts it short: off the ground, or off a wall it has run into.
    const side = this.grounded ? 0 : this.wall();
    if (side) { this.wallCoyote = T.coyote; this.wallSide = side; }
    if (this.t >= T.dodgeTime) b.vx = this.facing * T.runSpeed;
    else if (!((this.coyote > 0 || side) && this.t > 90 && this.tryJump())) return;
    this.dodgeCd = T.dodgeCooldown;
    this.set('move');
  }
}
