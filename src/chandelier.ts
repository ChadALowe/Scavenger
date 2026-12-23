// The boss of Hotel Meridian: a hermit crab that has moved into the ballroom's chandelier.
import type Phaser from 'phaser';
import type { GameScene } from './scene';
import { Titan, ceiling } from './enemy';
import { T } from './tuning';
import { TILE, approach, clamp, hits, type Rect } from './geom';
import { sfx } from './sfx';
import { addSprite, setPose, type Pose } from './art';
import type { ClipId } from './sound/clips';

const HANG = 104;          // px from the ceiling to its feet when it hangs there
const SWAY = 3.7 * TILE;   // how far it creeps from the middle of the ceiling: then the balconies are in its way
const STRAIN = 8;          // damage it takes up there before it lets go. A crystal sent back is enough by itself
/** ms of everything it does. The warnings and the pauses get shorter when it is angry. */
const MS = { wake: 990, tellDrop: 440, land: 280, tellRain: 420, back: 2900, rise: 480, tellSnap: 400, snap: 180, tellSpin: 460, giddy: 1450, tellFling: 380, fling: 240, climb: 250, grip: 140, rest: 430 };

/**
 * On the ceiling it creeps after the hero, lets itself drop, or rains crystals. On the floor it snaps, throws, and spins right
 * across the room with everything drawn in, when hardly anything gets through to it. It is wide open on its back, after a fall from the ceiling,
 * and giddy for a moment after a spin.
 */
export class Chandelier extends Titan {
  readonly title = 'The permanent guest';
  readonly tune = 'guest';
  readonly calls = ['guest', 'checkout', 'guest2'] as const;
  readonly later = true; // when it is down on the floor: the radio would hide it up there
  worth = 25;
  readonly remains = true;
  protected skin: 'metal' | 'flesh' = 'metal';
  protected deathMs = 390;
  private up = true;
  private strain = 0;
  private moves = 0;     // attacks since it last came down or went up
  private turns = 0;     // walls it still bounces off
  private last = '';
  private thrown = 0;    // crystals of this shower so far
  private aim = 0;       // where they come down
  private raged = false;
  private readonly home: number;
  private readonly floor: number;
  constructor(s: GameScene, x: number, f: number, a: number, b: number) {
    super(s, 'chandelier', x, ceiling(s, x, f) + HANG, 88, HANG, 120, a, b);
    this.home = x; this.floor = f;
    this.state = 'wake';
    sfx('chandelier-wake', x);
  }
  get base() { return this.floor; }
  get high() { return this.up; }
  private get quick() { return this.angry ? 0.78 : 1; }
  get hum(): [ClipId, number, number] | null { return this.state === 'spin' ? ['whirl', 1.5, this.angry ? 1.2 : 1] : null; }

  update(dt: number) {
    const steps = Math.floor(this.stride / 29);
    this.move(dt);
    if (Math.floor(this.stride / 29) > steps && ['walk', 'seek', 'hang'].includes(this.state)) sfx('chandelier-step', this.cx, this.up ? 0.6 : 1);
  }
  private move(dt: number) {
    if (!this.up) { super.update(dt); return; }
    const { body, home } = this;
    this.t += dt; this.flash -= dt;
    this.stride += Math.abs(body.vx) * dt / 1000;
    this.think(dt);
    if (!this.up) return;
    body.drop = 1000; body.vy = -120; // held against the ceiling
    if ((this.cx <= home - SWAY && body.vx < 0) || (this.cx >= home + SWAY && body.vx > 0)) body.vx = 0;
  }

  protected think(dt: number) {
    const { body, scene, quick, t } = this, p = scene.player, s = dt / 1000, to = this.toPlayer, far = Math.abs(to);
    if (this.angry && !this.raged) { this.raged = true; sfx('chandelier-angry', this.cx); scene.shake(4, 300); }
    if (this.angry && Math.random() < dt / 260) scene.burst(this.cx + (Math.random() - 0.5) * 80, this.cy, 1, 0xffc46a, 60); // its candles gutter
    switch (this.state) {
      case 'wake': if (t > MS.wake) this.set('hang'); break;

      // --- on the ceiling ---
      case 'hang': {
        const way = clamp(p.cx + p.body.vx * 0.15, this.home - SWAY, this.home + SWAY) - this.cx;
        if (Math.abs(way) > 8) this.facing = way < 0 ? -1 : 1;
        body.vx = approach(body.vx, Math.sign(way) * Math.min(this.angry ? 135 : 105, Math.abs(way) * 4), 420 * s);
        if (p.state === 'dead') break;
        if (this.moves > 1 ? t > 700 * quick : t > 600 * quick && far < 34 && p.cy > this.feet) this.tell('tellDrop');
        else if (t > 1400 * quick) { this.aim = p.cx; this.thrown = 0; this.tell('tellRain'); }
        break;
      }
      case 'tellDrop': if (t > MS.tellDrop * quick) { this.letGo('drop', 340); sfx('chandelier-drop', this.cx); } break;
      case 'tellRain': if (t > MS.tellRain * quick) this.set('rain'); break;
      case 'rain': {
        const n = this.angry ? 7 : 5;
        for (; this.thrown < n && t > this.thrown * 85; this.thrown++) {
          const i = this.thrown, step = i % 2 ? (i + 1) / 2 : -i / 2; // the first where the hero was, the others to both sides
          this.crystal(this.cx + (i % 3 - 1) * 30, this.feet - 6, this.aim + step * 68, 0.95);
        }
        if (t > n * 85 + 160) { this.moves++; this.set('hang'); }
        break;
      }
      case 'drop':
        if (hits(this.rect, p.rect)) p.hurt(2, this.cx);
        if (body.down) {
          scene.shake(8, 260);
          scene.burst(this.cx, this.feet, 16, 0xc3a86a, 240);
          sfx('chandelier-land', this.cx);
          this.waves(this.angry ? 290 : 235);
          this.moves = 0;
          this.set('land');
          scene.greet(this);
        }
        break;
      case 'land': if (t > MS.land) this.set('rest'); break;

      // --- shot down: it cannot get up at once ---
      case 'fall':
        if (body.down) {
          body.vx = 0;
          this.skin = 'flesh'; this.moves = 0;
          scene.shake(7, 300);
          scene.burst(this.cx, this.feet, 22, 0x9fe8d8, 260);
          sfx('chandelier-land', this.cx); sfx('glass', this.cx);
          this.set('back');
          scene.greet(this);
        }
        break;
      case 'back': body.vx = approach(body.vx, 0, 500 * s); if (t > MS.back * quick) { this.skin = 'metal'; this.set('rise'); } break;
      case 'rise': if (t > MS.rise) this.set('walk'); break;

      // --- on the floor ---
      case 'walk':
        if (t > 160) this.face();
        body.vx = approach(body.vx, far > 74 ? this.facing * (this.angry ? 112 : 84) : 0, 420 * s);
        if (p.state !== 'dead') this.choose(far);
        break;
      case 'rest': body.vx = approach(body.vx, 0, 900 * s); if (t > MS.rest * quick) this.set('walk'); break;
      case 'tellSnap': if (t > MS.tellSnap * quick) { body.vx = this.facing * 260; this.set('snap'); sfx('chandelier-snap', this.cx + this.facing * 60); } break;
      case 'snap': {
        body.vx = approach(body.vx, 0, 1500 * s);
        const claw: Rect = { x: this.facing > 0 ? this.cx + 10 : this.cx - 114, y: this.feet - 72, w: 104, h: 64 };
        if (t > 30 && t < 150 && hits(claw, p.rect)) p.hurt(1, this.cx);
        if (t > MS.snap) this.set('rest');
        break;
      }
      case 'tellFling': if (t > MS.tellFling * quick) this.set('fling'); break;
      case 'fling':
        if (t > 70 && t - dt <= 70) this.volley();
        if (t > MS.fling) this.set('rest');
        break;
      case 'tellSpin': if (t > MS.tellSpin * quick) { this.turns = this.angry ? 2 : 1; this.set('spin'); } break;
      case 'spin': {
        body.vx = approach(body.vx, this.facing * (this.angry ? 375 : 315), 1500 * s);
        if (this.shell.some(r => hits(r, p.rect))) p.hurt(1, this.cx);
        if (Math.floor(t / 70) !== Math.floor((t - dt) / 70)) scene.burst(this.cx - this.facing * 40, this.feet - 4, 1, 0xffc46a, 120, -this.facing);
        if (this.facing < 0 ? body.x > this.minX + 5 : body.x + this.w < this.maxX - 5) break;
        scene.shake(4, 160);
        scene.burst(this.cx + this.facing * 54, this.feet - 26, 10, 0xc3a86a, 200, -this.facing);
        sfx('clank', this.cx); sfx('chandelier-ring', this.cx);
        this.facing = -this.facing;
        if (this.turns-- > 0) { body.vx = this.facing * 150; break; }
        body.vx = this.facing * 90;
        this.set('giddy');
        break;
      }
      case 'giddy': body.vx = approach(body.vx, 0, 200 * s); if (t > MS.giddy * quick) this.set('walk'); break;

      // --- and back up ---
      case 'seek': {
        const way = clamp(this.cx, this.home - SWAY + 6, this.home + SWAY - 6) - this.cx;
        if (Math.abs(way) > 5) { this.facing = way < 0 ? -1 : 1; body.vx = approach(body.vx, this.facing * 150, 600 * s); break; }
        body.vx = 0;
        this.face();
        this.set('climb');
        break;
      }
      case 'climb':
        body.vx = 0;
        if (t < MS.climb) break;
        if (t - dt < MS.climb) sfx('chandelier-climb', this.cx);
        else if (body.vy > -300) { // it has met the ceiling
          this.up = true; this.strain = 0; this.moves = 0;
          scene.shake(3, 140);
          scene.burst(this.cx, body.y, 8, 0x6b7778, 90);
          this.set('grip');
          break;
        }
        body.vy = -640; body.drop = 1500;
        break;
      case 'grip': if (t > MS.grip) this.set('hang'); break;
    }
  }

  /** What to do next, when it has walked for a moment. */
  private choose(far: number) {
    const { t, quick, last } = this, pick = (what: string) => { this.last = what; this.moves++; this.tell(what); };
    if (t > 380 * quick && this.moves >= (this.angry ? 4 : 3)) { this.set('seek'); return; }
    if (t > 320 * quick && far < 118 && last !== 'tellSnap') { pick('tellSnap'); return; }
    if (t < 850 * quick) return;
    pick(last === 'tellSpin' ? 'tellFling' : last === 'tellFling' ? 'tellSpin' : this.scene.rng() < 0.55 ? 'tellSpin' : 'tellFling');
  }
  /** What hits while it spins: the wide ring near the floor, and the stem in the middle. */
  private get shell(): Rect[] { return [{ x: this.cx - 53, y: this.feet - 38, w: 106, h: 38 }, { x: this.cx - 20, y: this.feet - 90, w: 40, h: 90 }]; }

  /** Throw a crystal from (x, y) so that it comes down on `at`, level with the hero's feet, after `quickest` seconds or, if that is far away, a little later. */
  private crystal(x: number, y: number, at: number, quickest: number) {
    const g = 640, air = Math.max(quickest, Math.abs(at - x) / 440), down = this.scene.player.body.feet - 6 - y;
    this.scene.fire({ x, y, w: 12, h: 14, vx: (at - x) / air, vy: down / air - g * air / 2, g, friendly: false, damage: 1, life: 4000, kind: 'glass', owner: this });
    sfx('crystal', x, 0.6);
  }
  /** A fan of them, with room to stand between any two. */
  private volley() {
    const n = this.angry ? 7 : 5, x = this.cx + this.facing * 44, y = this.feet - 104;
    for (let i = 0; i < n; i++) this.crystal(x, y, this.scene.player.cx + (i - (n - 1) / 2) * 74, 0.72 + i % 2 * 0.12);
    sfx('chandelier-fling', this.cx);
  }
  private waves(speed: number) {
    for (const dir of [-1, 1]) this.scene.fire({
      x: this.cx + dir * 58, y: this.feet - 13, w: 24, h: 26, vx: dir * speed, vy: 0, g: 0, friendly: false, damage: 1, life: 3000, kind: 'wave', owner: this,
    });
  }
  private letGo(state: string, speed: number) { this.up = false; this.body.drop = 1500; this.body.vy = speed; this.set(state); }

  takeHit(damage: number, dir: number, knock: number, melee: boolean) {
    if (this.state === 'spin') { // drawn in: nothing to hit but brass
      sfx('clank', this.cx);
      this.scene.burst(this.cx - dir * 46, this.scene.player.cy, 5, 0xffffff, 170, -dir);
      if (melee) this.scene.player.body.vx = -dir * 190;
      return;
    }
    super.takeHit(this.state === 'back' ? damage * 1.5 : damage, dir, knock, melee);
    if (!this.up || this.dead || this.state === 'wake') return;
    this.strain += damage;
    if (this.strain < STRAIN && damage < 4) return;
    this.letGo('fall', 30);
    this.body.vx = dir * 40;
    this.scene.freeze(80);
    sfx('chandelier-slip', this.cx);
  }
  /** Something heavy stops a spin. */
  private stop(damage: number, dir: number, knock: number) {
    this.scene.freeze(70);
    this.body.vx = dir * 60;
    this.set('giddy');
    this.takeHit(damage / 2, dir, knock, false);
  }
  pierce(damage: number, dir: number, knock: number) { if (this.state !== 'spin') super.pierce(damage, dir, knock); else if (damage < 6) super.takeHit(damage / 2, dir, knock, false); else this.stop(damage, dir, knock); }
  smash(damage: number, dir: number, knock: number) { if (this.state === 'spin') this.stop(damage, dir, knock); else super.smash(damage, dir, knock); }

  protected die(dir: number) {
    const { scene } = this;
    super.die(dir);
    scene.burst(this.cx, this.cy, 40, 0x9fe8d8, 340);
    scene.freeze(220);
    scene.shake(10, 600);
    scene.passers.push(new Runaway(scene, this.cx, this.feet, this.floor, this.minX - 3 * TILE));
    scene.bossDied(this);
  }

  protected pose(): Pose {
    const { state, t, quick } = this, of = (tag: keyof typeof MS, how = 1): Pose => [tag, t / (MS[tag] * how)];
    this.tint = this.angry ? 0xffd9cc : 0xffffff;
    switch (state) {
      case 'wake': case 'land': case 'rise': case 'snap': case 'fling': case 'grip': return of(state);
      case 'climb': return ['climb', t < MS.climb ? 0 : 0.34 + (t - MS.climb) / 220];
      case 'tellDrop': case 'tellRain': case 'tellSnap': case 'tellSpin': case 'tellFling': return of(state, quick);
      case 'drop': return ['drop', (t / 120) % 1];
      case 'rain': return ['rain', (t / 180) % 1];
      case 'fall': return ['fall', t / 520];
      case 'back': return ['back', (t / 480) % 1];
      case 'spin': return ['spin', (t / 270) % 1];
      case 'giddy': return ['giddy', (t / 560) % 1];
      case 'hang': return Math.abs(this.body.vx) > 8 ? ['creep', (this.stride / 58) % 1] : ['hang', this.loop(680)];
      default: return Math.abs(this.body.vx) > 8 ? ['walk', (this.stride / 58) % 1] : ['idle', this.loop(680)];
    }
  }
}

/** Without its shell it is a small thing, and in a hurry. It leaves by the door it came in, years ago. */
class Runaway {
  private readonly img: Phaser.GameObjects.Image;
  private t = 0;
  private vy = 0;
  private run = 0;
  constructor(private scene: GameScene, private x: number, private y: number, private floor: number, private exit: number) {
    this.img = addSprite(scene, 'chandelier', ['bare', 0], 2.32).setVisible(false);
  }
  /** False once it is gone. */
  update(dt: number) {
    const s = dt / 1000;
    if (this.y < this.floor) { this.y = Math.min(this.floor, this.y + (this.vy = Math.min(T.maxFall, this.vy + T.gravity * s)) * s); return true; } // it is still falling, together with the wreck
    const before = this.t;
    this.t += dt;
    if (before < 420 && this.t >= 420) { this.scene.burst(this.x, this.y - 30, 10, 0xc3a86a, 150); sfx('chandelier-out', this.x); }
    if (before < 1500 && this.t >= 1500) sfx('chandelier-flee', this.x);
    if (this.t < 1500) return true;
    this.x -= 210 * s; this.run += 210 * s;
    return this.x > this.exit;
  }
  draw() {
    const out = this.t > 420, k = (this.t - 420) / 1080;
    this.img.setVisible(out).setAlpha(clamp((this.x - this.exit) / 40, 0, 1));
    if (out) setPose(this.img, this.t < 1500 ? ['bare', (k * 1.5) % 1] : ['flee', (this.run / 62) % 1], this.x, this.floor, -1);
  }
  destroy() { this.img.destroy(); }
}
