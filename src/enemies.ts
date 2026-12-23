import type { GameScene } from './scene';
import type { Kind } from './areas/area';
import { T } from './tuning';
import { Enemy, TELL, Titan, ceiling } from './enemy';
import { Begonia } from './begonia';
import { Chandelier } from './chandelier';
import { approach, clamp, hits, type Rect } from './geom';
import { sfx } from './sfx';
import type { Pose } from './art';
import type { ClipId } from './sound/clips';

/** Fast and fragile: crouches, then leaps. */
class Hound extends Enemy {
  worth = 2;
  constructor(s: GameScene, x: number, f: number, a: number, b: number) { super(s, 'hound', x, f, 46, 28, 6, a, b); }
  protected think(dt: number) {
    const grounded = this.body.down;
    switch (this.state) {
      case 'idle':
        if (this.sees(260)) {
          this.face();
          this.body.vx = approach(this.body.vx, this.facing * 130, 600 * dt / 1000);
          if (Math.abs(this.toPlayer) < 150 && this.t > 350) this.tell('tell');
        } else {
          if (this.body.x <= this.minX + 2) this.facing = 1;
          if (this.body.x + this.w >= this.maxX - 2) this.facing = -1;
          this.body.vx = this.facing * 45;
        }
        break;
      case 'tell':
        if (this.t > 360) { this.body.vx = this.facing * 330; this.body.vy = -210; this.set('leap'); sfx('hound-leap', this.cx); }
        break;
      case 'leap':
        if (hits(this.rect, this.scene.player.rect)) this.scene.player.hurt(1, this.cx);
        if (grounded && this.t > 120) { this.body.vx = 0; this.set('rest'); }
        break;
      case 'rest': if (this.t > 650) this.set('idle'); break;
    }
  }
  protected pose(): Pose {
    if (this.stun > 0) return ['hurt', 0];
    switch (this.state) {
      case 'tell': return ['tell', this.t / 360];
      case 'leap': return ['leap', this.body.vy < 0 ? 0 : 0.99];
      case 'rest': return ['rest', this.t / 650];
      default: return ['run', (this.stride / 46) % 1];
    }
  }
}

/** Keeps its distance and fires a slow bullet that the blade can send back. */
class Scavenger extends Enemy {
  worth = 3;
  constructor(s: GameScene, x: number, f: number, a: number, b: number) { super(s, 'scavenger', x, f, 24, 58, 6, a, b); }
  protected think(dt: number) {
    switch (this.state) {
      case 'idle': {
        const seen = this.sees(330, 130), close = Math.abs(this.toPlayer) < 110;
        if (seen) this.face();
        this.body.vx = approach(this.body.vx, seen && close ? -this.facing * 80 : 0, 500 * dt / 1000);
        if (seen && this.t > 700 && this.scene.clear(this.cx, this.cy - 8, this.scene.player.cx, this.scene.player.cy)) this.tell('tell');
        break;
      }
      case 'tell':
        if (this.t > 480) {
          const p = this.scene.player, dx = p.cx - this.cx, dy = p.cy - (this.cy - 8), d = Math.hypot(dx, dy) || 1;
          this.scene.fire({
            x: this.cx + this.facing * 20, y: this.cy - 8, w: 10, h: 8, vx: dx / d * 250, vy: dy / d * 250,
            g: 0, friendly: false, damage: 1, life: 2600, kind: 'bullet', owner: this,
          });
          sfx('scavenger-shot', this.cx);
          this.set('rest');
        }
        break;
      case 'rest': if (this.t > 800) this.set('idle'); break;
    }
  }
  protected pose(): Pose {
    if (this.stun > 0) return ['hurt', 1 - this.stun / 230];
    switch (this.state) {
      case 'tell': return ['tell', this.t / 480];
      case 'rest': if (this.t < 270) return ['fire', this.t / 270];
    }
    return Math.abs(this.body.vx) > 10 ? ['walk', (this.stride / 40) % 1] : ['idle', this.loop(700)];
  }
}

/** Slow and armoured from the front. Open from behind, and after its slam. */
class Brute extends Enemy {
  worth = 8;
  protected readonly skin = 'metal';
  protected readonly tread = 22;
  constructor(s: GameScene, x: number, f: number, a: number, b: number) { super(s, 'brute', x, f, 50, 78, 22, a, b); }
  guarded(dir: number) { return this.state !== 'rest' && dir === -this.facing; }
  private get slam(): Rect { return { x: this.facing > 0 ? this.cx : this.cx - 92, y: this.feet - 70, w: 92, h: 70 }; }
  protected think(dt: number) {
    switch (this.state) {
      case 'idle':
        if (this.sees(300, 120)) {
          // Turns slowly, so dodging through it buys a free hit.
          if (this.t > 450) this.face();
          this.body.vx = approach(this.body.vx, this.facing * 55, 300 * dt / 1000);
          if (Math.abs(this.toPlayer) < 85 && this.t > 500) this.tell('tell');
        } else this.body.vx = 0;
        break;
      case 'tell':
        if (this.t > 620) { this.set('slam'); this.scene.shake(6, 200); this.scene.burst(this.cx + this.facing * 60, this.feet, 14, 0x9aa0a6, 200); sfx('brute-slam', this.cx + this.facing * 40); }
        break;
      case 'slam':
        if (hits(this.slam, this.scene.player.rect)) this.scene.player.hurt(2, this.cx);
        if (this.t > 110) this.set('rest');
        break;
      case 'rest': if (this.t > 1100) this.set('idle'); break;
    }
  }
  takeHit(damage: number, dir: number, knock: number, melee: boolean) {
    if (this.guarded(dir)) {
      sfx('clank', this.cx);
      this.scene.burst(this.cx + this.facing * 28, this.cy, 5, 0xffffff, 170, -dir);
      if (melee) this.scene.player.body.vx = -dir * 130; // bounce off the armour
      return;
    }
    super.takeHit(damage, dir, knock, melee);
  }
  protected stagger(dir: number) { this.body.vx = dir * 25; } // too heavy to interrupt
  /** Knocks it off its feet for a moment, armour or not. */
  pierce(damage: number, dir: number, knock: number) {
    this.set('rest'); this.t = 200;
    super.takeHit(damage, dir, knock, false);
  }
  smash(damage: number, dir: number, knock: number) {
    if (this.guarded(dir)) { sfx('clank', this.cx); sfx('warden-break', this.cx, 0.6); this.pierce(damage / 2, dir, knock); } else super.takeHit(damage, dir, knock, true); // the armour takes half of it
  }
  protected pose(): Pose {
    switch (this.state) {
      case 'tell': return ['tell', this.t / 620];
      case 'slam': return ['slam', this.t / 110];
      case 'rest': return ['rest', this.t / 1100];
      default: return Math.abs(this.body.vx) > 8 ? ['walk', (this.stride / 44) % 1] : ['idle', this.loop(800)];
    }
  }
}

const HOVER = 106; // px between the floor and a magpie
/**
 * A salvage drone. Follows overhead, warns, then drops a canister that goes off a moment after it lands.
 * Any hit during the warning sets the load off in its claws, and the blade can send a dropped one flying.
 */
class Magpie extends Enemy {
  worth = 3;
  protected readonly skin = 'metal';
  readonly flies = true;
  get base() { return this.home + 22 + HOVER; }
  protected deathMs = 520;
  private readonly home: number;
  constructor(s: GameScene, x: number, f: number, a: number, b: number) {
    super(s, 'magpie', x, f - HOVER, 34, 22, 4, a, b);
    this.home = f - HOVER - 22;
  }
  arrive() { this.body.y -= 130; this.face(); }
  update(dt: number) {
    const { body } = this, s = dt / 1000;
    this.t += dt; this.flash -= dt;
    body.drop = 1000; // thin platforms are no obstacle
    if (this.stun > 0) { this.stun -= dt; body.vx = approach(body.vx, 0, 500 * s); } else this.think(dt);
    const y = this.home + (this.state === 'rest' ? -26 : 0) + Math.sin(this.scene.clock / 300 + this.minX) * 4;
    body.vy = clamp((y - body.y) * 5, -160, 260);
    if ((body.x <= this.minX && body.vx < 0) || (body.x + this.w >= this.maxX && body.vx > 0)) body.vx = 0;
  }
  protected think(dt: number) {
    const to = this.toPlayer, seen = this.sees(290, 190), s = dt / 1000, { body } = this;
    switch (this.state) {
      case 'idle':
        if (seen) { this.set('follow'); break; }
        if (body.x <= this.minX + 2) this.facing = 1;
        if (body.x + this.w >= this.maxX - 2) this.facing = -1;
        body.vx = approach(body.vx, this.facing * 40, 160 * s);
        break;
      case 'follow':
        this.face();
        body.vx = approach(body.vx, Math.sign(to) * Math.min(110, Math.abs(to) * 4), 260 * s);
        if (this.t > 700 && (Math.abs(to) < 28 || this.t > 2200)) this.tell('tell');
        else if (!seen) this.set('idle');
        break;
      case 'tell':
        if (this.t > 520) {
          this.scene.fire({ x: this.cx, y: this.feet + 6, w: 14, h: 14, vx: 0, vy: 0, g: 900, friendly: false, damage: 1, life: 6000, kind: 'canister' });
          sfx('magpie-drop', this.cx);
          this.set('rest');
        }
        break;
      case 'rest':
        body.vx = approach(body.vx, -(Math.sign(to) || 1) * 90, 200 * s);
        if (this.t > 1300) this.set('idle');
        break;
    }
  }
  takeHit(damage: number, dir: number, knock: number, melee: boolean) {
    const loaded = this.state === 'tell', { cx, feet } = this;
    super.takeHit(loaded ? this.hp : damage, dir, knock * 0.6, melee);
    if (loaded) this.scene.blast(cx, feet, true);
  }
  protected stagger(dir: number, knock: number) { super.stagger(dir, knock); this.set('rest'); this.t = 800; }
  protected pose(): Pose {
    if (this.stun > 0) return ['hurt', 0];
    if (this.state === 'tell') return ['tell', this.t / 520];
    return [this.state === 'rest' ? 'empty' : 'fly', this.loop(320)];
  }
}

/**
 * Walks behind a carriage door that stops everything from the front, and rams with it.
 * The third swing or anything heavier breaks the guard. So does patience: after a ram he is out of breath, and he turns slowly.
 */
class Warden extends Enemy {
  worth = 5;
  protected deathMs = 660;
  private behind = 0; // ms the hero has been at his back
  constructor(s: GameScene, x: number, f: number, a: number, b: number) { super(s, 'warden', x, f, 26, 60, 12, a, b); }
  private get open() { return ['rest', 'broken', 'turn'].includes(this.state); }
  guarded(dir: number) { return !this.open && dir === -this.facing; }
  private get door(): Rect { return { x: this.facing > 0 ? this.cx : this.cx - 46, y: this.body.y, w: 46, h: 56 }; }
  protected think(dt: number) {
    const { body } = this, to = this.toPlayer, back = to * this.facing < 0;
    switch (this.state) {
      case 'idle': {
        const seen = this.sees(330, 110);
        this.behind = seen && back ? this.behind + dt : 0;
        if (this.behind > 360) { this.behind = 0; body.vx = 0; this.set('turn'); break; }
        body.vx = approach(body.vx, seen && !back && Math.abs(to) > 58 ? this.facing * 64 : 0, 420 * dt / 1000);
        if (seen && !back && Math.abs(to) < 96 && this.t > 520) this.tell('tell');
        break;
      }
      case 'turn': if (this.t > 180) { this.facing = -this.facing; this.set('idle'); this.t = 250; } break;
      case 'tell':
        if (this.t > 440) { body.vx = this.facing * 350; this.set('bash'); sfx('warden-bash', this.cx); }
        break;
      case 'bash':
        if (hits(this.door, this.scene.player.rect) && this.scene.player.hurt(1, this.cx)) this.scene.player.body.vx = this.facing * 330;
        if (this.t > 240) this.set('rest');
        break;
      case 'rest': body.vx = approach(body.vx, 0, 1300 * dt / 1000); if (this.t > 780) this.set('idle'); break;
      case 'broken': body.vx = approach(body.vx, 0, 420 * dt / 1000); if (this.t > 1300) this.set('idle'); break;
    }
  }
  private crack(dir: number) {
    this.set('broken');
    this.body.vx = dir * 130;
    this.scene.burst(this.cx - dir * 20, this.cy - 6, 12, 0xf2f5e8, 230, dir);
    this.scene.freeze(80); this.scene.shake(4, 150);
    this.scene.hazards.show('crash', this.cx - dir * 16, this.feet);
    sfx('warden-break', this.cx);
  }
  takeHit(damage: number, dir: number, knock: number, melee: boolean) {
    if (!this.guarded(dir)) { super.takeHit(damage, dir, knock, melee); return; }
    if (melee && knock > 200) { this.crack(dir); return; }
    sfx('clank', this.cx);
    this.scene.burst(this.cx + this.facing * 24, this.cy - 4, 5, 0xffffff, 170, -dir);
    this.body.vx += dir * 30;
    if (melee) this.scene.player.body.vx = -dir * 150; // bounce off the door
  }
  protected stagger(dir: number, knock: number) {
    this.body.vx = dir * knock * 0.5;
    if (!this.open) { this.stun = 180; this.set('idle'); }
  }
  pierce(damage: number, dir: number, knock: number) {
    if (!this.open) this.crack(dir);
    super.takeHit(damage, dir, knock, false);
  }
  smash(damage: number, dir: number, knock: number) {
    if (this.guarded(dir)) this.pierce(damage / 2, dir, knock); else super.takeHit(damage, dir, knock, true);
  }
  protected pose(): Pose {
    if (this.stun > 0) return ['hurt', 1 - this.stun / 180];
    switch (this.state) {
      case 'tell': return ['tell', this.t / 440];
      case 'bash': return ['bash', this.t / 240];
      case 'rest': return ['rest', this.t / 780];
      case 'broken': return ['broken', this.t / 1300];
      case 'turn': return ['turn', this.t / 180];
      default: return Math.abs(this.body.vx) > 8 ? ['walk', (this.stride / 44) % 1] : ['idle', this.loop(800)];
    }
  }
}

/**
 * Lives on the ceiling: follows overhead, glows, lets go. Then it lies on its back for a moment before it leaps up again.
 * Any hit up there knocks it down.
 */
class Crawler extends Enemy {
  worth = 3;
  protected deathMs = 620;
  private up = true;
  private readonly floor: number;
  constructor(s: GameScene, x: number, f: number, a: number, b: number) {
    super(s, 'crawler', x, ceiling(s, x, f) + 24, 40, 24, 5, a, b);
    this.floor = f;
  }
  get base() { return this.floor; }
  get high() { return this.up; }
  get bar() { return this.up ? this.feet + 10 : this.body.y - 22; }
  arrive() { this.face(); }
  update(dt: number) {
    if (!this.up) { super.update(dt); return; }
    const { body } = this;
    this.t += dt; this.flash -= dt;
    this.stride += Math.abs(body.vx) * dt / 1000;
    this.think(dt);
    if (!this.up) return;
    body.drop = 1000; body.vy = -120; // held against the ceiling
    if ((body.x <= this.minX && body.vx < 0) || (body.x + this.w >= this.maxX && body.vx > 0)) body.vx = 0;
  }
  private letGo(state: string) { this.up = false; this.body.drop = 0; this.body.vy = 40; this.set(state); }
  protected think(dt: number) {
    const { body, scene } = this, p = scene.player, s = dt / 1000;
    switch (this.state) {
      case 'idle':
        if (this.sees(260, 340) && p.cy > this.cy) { this.set('follow'); break; }
        if (body.x <= this.minX + 2) this.facing = 1;
        if (body.x + this.w >= this.maxX - 2) this.facing = -1;
        body.vx = approach(body.vx, this.facing * 30, 200 * s);
        break;
      case 'follow': {
        const to = p.cx + p.body.vx * 0.22 - this.cx; // where the hero is going
        if (Math.abs(to) > 6) this.facing = to < 0 ? -1 : 1;
        body.vx = approach(body.vx, Math.sign(to) * Math.min(132, Math.abs(to) * 5), 520 * s);
        if (this.t > 480 && Math.abs(to) < 26) this.tell('tell');
        else if (!this.sees(300, 360)) this.set('idle');
        break;
      }
      case 'tell':
        if (Math.floor(this.t / 90) !== Math.floor((this.t - dt) / 90)) scene.burst(this.cx, body.y, 1, 0x6b7778, 40); // crumbs from the ceiling
        if (this.t > 420) { this.letGo('drop'); sfx('crawler-drop', this.cx); }
        break;
      case 'drop':
        if (hits(this.rect, p.rect)) p.hurt(1, this.cx);
        if (body.down) this.land(0);
        break;
      case 'tumble': if (body.down) this.land(-350); break;
      case 'rest': body.vx = approach(body.vx, 0, 700 * s); if (this.t > 1000) this.set('crouch'); break;
      case 'crouch': body.vx = 0; if (this.t > 190) { this.set('rise'); body.vy = -580; body.drop = 1500; sfx('crawler-drop', this.cx, 0.5); } break;
      case 'rise':
        if (body.vy > -200) { // it has met the ceiling
          this.up = true; this.body.vx = 0; this.set('idle');
          scene.burst(this.cx, body.y, 4, 0x6b7778, 60);
        } else body.vy = -580;
        break;
    }
  }
  private land(t: number) {
    this.set('rest'); this.t = t;
    this.scene.burst(this.cx, this.feet, 7, 0x777a80, 110);
    this.scene.shake(2, 100);
    sfx('crawler-land', this.cx);
  }
  protected stagger(dir: number, knock: number) {
    if (this.up) this.letGo('tumble');
    else if (this.state === 'crouch') { this.set('rest'); this.t = 600; }
    this.body.vx = dir * knock * 0.6;
  }
  protected pose(): Pose {
    switch (this.state) {
      case 'tell': return ['tell', this.t / 420];
      case 'drop': return ['drop', (this.t / 140) % 1];
      case 'tumble': return ['tumble', (this.t / 180) % 1];
      case 'rest': return ['rest', this.t / 1000];
      case 'crouch': return ['crouch', this.t / 190];
      case 'rise': return ['rise', this.t / 160];
      default: return Math.abs(this.body.vx) > 8 ? ['creep', (this.stride / 44) % 1] : ['cling', this.loop(1020)];
    }
  }
}

/** A plant that defends itself: lobs seeds that burst into clouds, and blows one around itself when someone comes close. The blade can send its seeds away. */
class Spitter extends Enemy {
  worth = 4;
  protected readonly skin = 'plant';
  protected deathMs = 720;
  constructor(s: GameScene, x: number, f: number, a: number, b: number) { super(s, 'spitter', x, f, 32, 48, 8, a, b); }
  /** Grows out of the ground when it joins a fight. */
  arrive() { this.face(); this.set('sprout'); }
  protected think(dt: number) {
    const { scene, facing } = this, p = scene.player;
    this.body.vx = approach(this.body.vx, 0, 900 * dt / 1000);
    switch (this.state) {
      case 'sprout': if (this.t > 550) this.set('idle'); break;
      case 'idle': {
        const seen = this.sees(320, 210), near = Math.abs(this.toPlayer) < 76 && Math.abs(p.cy - this.cy) < 70;
        if (seen) this.face();
        if (seen && near && this.t > 320) this.tell('tellPuff');
        else if (seen && !near && this.t > 950 && scene.clear(this.cx, this.body.y - 4, p.cx, p.cy)) this.tell('tell');
        break;
      }
      case 'tell':
        if (this.t > 560) {
          const x = this.cx + facing * 14, y = this.body.y - 2, g = 620;
          [0, 1].forEach(i => { // one to where the hero is, one to where the hero is going
            const air = 0.85 + i * 0.2, tx = p.cx + p.body.vx * 0.75 * i + (i && Math.abs(p.body.vx) < 40 ? facing * 54 : 0);
            scene.fire({ x, y, w: 12, h: 12, vx: clamp((tx - x) / air, -420, 420), vy: (p.body.feet - 8 - y) / air - g * air / 2, g, friendly: false, damage: 1, life: 4000, kind: 'spore', owner: this });
          });
          sfx('spitter-spit', this.cx);
          this.set('spit');
        }
        break;
      case 'spit': if (this.t > 230) this.set('rest'); break;
      case 'rest': if (this.t > 1250) this.set('idle'); break;
      case 'tellPuff': if (this.t > 500) { scene.hazards.cloud(this.cx, this.feet - 26, 1000); this.set('puff'); } break;
      case 'puff': if (this.t > 240) this.set('rest'); break;
    }
  }
  burn() { this.graze(2, 0); } // dry leaves
  /** Rooted, and a warning goes on whatever happens to it. */
  protected stagger() { if (!this.state.startsWith('tell')) this.stun = 110; }
  protected pose(): Pose {
    if (this.stun > 0) return ['hurt', 1 - this.stun / 110];
    switch (this.state) {
      case 'sprout': return ['sprout', this.t / 550];
      case 'tell': return ['tell', this.t / 560];
      case 'spit': return ['spit', this.t / 230];
      case 'rest': return ['rest', this.t / 1250];
      case 'tellPuff': return ['tellPuff', this.t / 500];
      case 'puff': return ['puff', this.t / 240];
      default: return ['idle', this.loop(1320)];
    }
  }
}

export function spawn(kind: Kind, s: GameScene, x: number, floor: number, a: number, b: number): Enemy {
  return new { hound: Hound, scavenger: Scavenger, brute: Brute, magpie: Magpie, warden: Warden, crawler: Crawler, spitter: Spitter, chandelier: Chandelier, begonia: Begonia }[kind](s, x, floor, a, b);
}

/**
 * Rogue salvage machine: charge, leap slam and junk volley. Below half health it is faster, and lets magpies out of its roof.
 * A magpie's charge sent back at it stops it for a moment, like running into the wall does.
 */
export class Boss extends Titan {
  readonly title = 'Salvage machine';
  readonly tune = 'boss';
  readonly calls = ['nine'] as const;
  protected readonly skin = 'metal';
  protected readonly tread = 78;
  private last = '';
  private repeats = 0;
  private smoke = 0;
  private bird: Magpie | null = null;
  private hatch = 1200; // ms until the next one
  private jolted = -Infinity;
  private raged = false;
  protected deathMs = 1100;
  constructor(s: GameScene, x: number, floor: number, a: number, b: number) {
    super(s, 'boss', x, floor, 104, 92, 150, a, b);
    this.state = 'wake';
    sfx('boss-wake', this.cx);
  }
  get hum(): [ClipId, number, number] | null {
    const runs = this.state === 'charge';
    return this.state === 'stunned' ? null : ['engine', runs ? 2 : 1.2, (runs ? 1.7 : this.state.startsWith('tell') ? 1.3 : 1) * (this.angry ? 1.15 : 1)];
  }
  private pick() {
    const all = ['tellCharge', 'tellLeap', 'tellVolley'];
    let next = all[Math.floor(this.scene.rng() * 3)];
    if (next === this.last && ++this.repeats > 1) next = all[(all.indexOf(next) + 1) % 3];
    if (next !== this.last) this.repeats = 0;
    this.last = next;
    this.tell(next);
    if (this.state === 'tellCharge') sfx('boss-charge', this.cx); else if (this.state === 'tellLeap') sfx('boss-leap', this.cx);
  }
  protected think(dt: number) {
    const p = this.scene.player, quick = this.angry ? 0.72 : 1;
    if (this.angry && !this.raged) { this.raged = true; sfx('boss-angry', this.cx); }
    if (this.angry && (this.smoke += dt) > 130) { // smokes from the exhausts below half health
      this.smoke = 0;
      this.scene.burst(this.cx - this.facing * 42, this.body.y + 6, 2, 0x4f5b60, 70);
    }
    if (this.angry && (!this.bird || this.bird.dead) && (this.hatch -= dt) < 0 && (this.state === 'idle' || this.state === 'rest')) {
      this.hatch = 7000;
      this.bird = new Magpie(this.scene, this.cx, this.feet, this.minX, this.maxX);
      this.bird.body.y = this.body.y - 20;
      this.scene.enemies.push(this.bird);
      this.scene.burst(this.cx, this.body.y, 12, 0x6b7778, 150);
      sfx('clunk', this.cx, 2);
    }
    const touch = (n: number) => { if (hits(this.rect, p.rect)) p.hurt(n, this.cx); };
    switch (this.state) {
      case 'wake': if (this.t > 1100) this.set('idle'); break;
      case 'idle':
        this.face();
        this.body.vx = approach(this.body.vx, 0, 900 * dt / 1000);
        if (this.t > 800 * quick && p.state !== 'dead') this.pick();
        break;
      case 'tellCharge':
        this.body.vx = -this.facing * 25;
        if (this.t > 700 * quick) this.set('charge');
        break;
      case 'charge': {
        this.body.vx = this.facing * (this.angry ? 500 : 420);
        touch(2);
        if (this.facing < 0 ? this.body.x <= this.minX + 4 : this.body.x + this.w >= this.maxX - 4) {
          this.body.vx = 0;
          this.scene.shake(8, 260);
          this.scene.burst(this.cx + this.facing * 50, this.cy, 18, 0x9aa0a6, 260, -this.facing);
          sfx('brute-slam', this.cx); sfx('boss-stun', this.cx);
          this.set('stunned');
        }
        break;
      }
      case 'stunned': if (this.t > 1500 * quick) this.set('idle'); break;
      case 'tellLeap':
        if (this.t > 560 * quick) {
          const air = 2 * 540 / T.gravity;
          this.body.vx = clamp(this.toPlayer / air, -420, 420); this.body.vy = -540;
          this.set('leap');
        }
        break;
      case 'leap':
        if (this.body.vy > 0) touch(2);
        if (this.body.down && this.t > 200) {
          this.body.vx = 0;
          this.scene.shake(8, 260);
          sfx('boss-land', this.cx);
          for (const dir of [-1, 1]) this.scene.fire({
            x: this.cx + dir * 60, y: this.feet - 13, w: 24, h: 26, vx: dir * (this.angry ? 320 : 250), vy: 0,
            g: 0, friendly: false, damage: 1, life: 3000, kind: 'wave', owner: this,
          });
          this.set('rest');
        }
        break;
      case 'rest': if (this.t > 750 * quick) this.set('idle'); break;
      case 'tellVolley':
        if (this.t > 520 * quick) {
          const n = this.angry ? 5 : 3;
          for (let i = 0; i < n; i++) {
            const air = 1.0 + i * 0.12, g = 700;
            const targetX = p.cx + (i - (n - 1) / 2) * 60;
            this.scene.fire({
              x: this.cx, y: this.body.y - 4, w: 16, h: 16, vx: (targetX - this.cx) / air, vy: -g * air / 2 + 50, g,
              friendly: false, damage: 1, life: 3000, kind: 'junk', owner: this,
            });
          }
          sfx('boss-volley', this.cx);
          this.set('rest');
        }
        break;
    }
  }
  takeHit(damage: number, dir: number, knock: number, melee: boolean) {
    super.takeHit(this.state === 'stunned' ? damage * 1.5 : damage, dir, knock, melee);
  }
  jolt() {
    if (this.scene.clock - this.jolted < 4000 || ['wake', 'leap', 'stunned'].includes(this.state)) return;
    this.jolted = this.scene.clock;
    this.body.vx = 0;
    this.scene.shake(6, 220);
    sfx('boss-stun', this.cx);
    this.set('stunned');
  }
  protected die(dir: number) {
    super.die(dir);
    this.scene.burst(this.cx, this.cy, 60, TELL, 380);
    this.scene.freeze(260);
    this.scene.shake(12, 700);
    this.scene.bossDied(this);
  }
  protected pose(): Pose {
    const quick = this.angry ? 0.72 : 1;
    this.tint = this.angry ? 0xffc9bd : 0xffffff;
    switch (this.state) {
      case 'wake': return ['wake', this.t / 1100];
      case 'tellCharge': return ['tellCharge', this.t / (700 * quick)];
      case 'charge': return ['charge', (this.stride / 78) % 1];
      case 'stunned': return ['stunned', (this.t / 520) % 1];
      case 'tellLeap': return ['tellLeap', this.t / (560 * quick)];
      case 'leap': return ['leap', this.body.vy < -120 ? 0 : this.body.vy < 120 ? 0.5 : 0.99];
      case 'tellVolley': return ['tellVolley', this.t / (520 * quick)];
      case 'rest': return [this.last === 'tellVolley' ? 'volley' : 'rest', this.t / (750 * quick)];
      default: return ['idle', this.loop(680)];
    }
  }
}
