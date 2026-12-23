// Places that hurt for a while: the clouds a spore bursts into, roots coming up through the floor, and burning ground. Also the pictures of blows that hit the ground.
import type Phaser from 'phaser';
import type { GameScene } from './scene';
import { addSprite, setPose } from './art';
import { TILE, hits, type Rect } from './geom';
import { sfx } from './sfx';

/** A cloud: ms it takes to open and to fade. It only hurts in between. */
const OPEN = 200, FADE = 440;
/** A fire: ms it burns, and ms between its bites. */
const SPLASH = 250, BURN = 2700, OUT = 400, BITE = 300;
const BLOWS = { quake: 280, crash: 210 };
/** A root: ms the floor glows before it comes up, ms it takes to do so, stands there, and goes back down. */
const CRACK = 640, BURST = 90, STAND = 240, SINK = 210;
interface Cloud { x: number; y: number; t: number; ms: number; img: Phaser.GameObjects.Image }

interface Blaze { x: number; y: number; t: number; img: Phaser.GameObjects.Image }
/** `where` decides on the place at the last moment, when `t` gets to 0. */
interface Root { x: number; y: number; t: number; where: () => number; img: Phaser.GameObjects.Image }
interface Blow { x: number; y: number; t: number; tag: keyof typeof BLOWS; img: Phaser.GameObjects.Image }

export class Hazards {
  private clouds: Cloud[] = [];
  /** Burning ground. */
  fires: Blaze[] = [];
  roots: Root[] = [];
  private blows: Blow[] = [];
  constructor(private s: GameScene) {}

  /** Spores hang around (x, y) for a while. */
  cloud(x: number, y: number, ms: number) {
    this.clouds.push({ x, y, t: 0, ms: ms + OPEN, img: addSprite(this.s, 'spores', ['open', 0], 2.63) });
    sfx('puff', x);
  }
  /** Set the ground under (x, y) on fire. Not where there is none within reach. */
  fire(x: number, y: number) {
    const { s } = this;
    let floor = Math.floor(y / 4) * 4;
    while (floor < y + 3 * TILE && !s.firmAt(x, floor)) floor += 4;
    s.burst(x, y, 14, 0xffe3a0, 220);
    if (!s.firmAt(x, floor)) return;
    for (let i = 0; i < 24 && s.solidAt(x, floor - 1); i++) floor -= 4;
    const ledge = s.world.ledges.find(l => l.still && l.on && x >= l.x && x < l.x + l.w && Math.abs(l.y - floor) < 12);
    if (ledge && !s.solidAt(x, floor + 2)) floor = ledge.y; else floor = Math.round(floor / TILE) * TILE;
    // Move it away from walls and edges, so that it does not burn on thin air.
    const good = (dx: number) => s.firmAt(x + dx, floor + 3) && !s.solidAt(x + dx, floor - 8);
    let left = 0, right = 0;
    while (left < 48 && good(-left - 8)) left += 8;
    while (right < 48 && good(right + 8)) right += 8;
    this.fires.push({ x: x + (right - left) / 2, y: floor, t: 0, img: addSprite(s, 'fire', ['splash', 0], 2.62) });
  }
  /** A root comes up through the floor after `delay` ms, wherever `where` says by then. Nothing happens on a platform. */
  root(where: () => number, floor: number, delay: number) { this.roots.push({ x: 0, y: floor, t: -delay, where, img: addSprite(this.s, 'begonia-root', ['crack', 0], 2.56).setVisible(false) }); }
  /** Only the picture of a blow, on the ground at (x, floor). */
  show(tag: Blow['tag'], x: number, floor: number) { this.blows.push({ x, y: floor, t: 0, tag, img: addSprite(this.s, 'fire', [tag, 0], 2.61) }); }

  /** Fire and explosions burn clouds away. */
  clearAir(r: Rect) { for (const c of this.clouds) if (c.t < c.ms && hits(r, this.reach(c))) { c.t = c.ms; this.s.burst(c.x, c.y, 10, 0xa7ad5a, 130); } }
  /** A little smaller than it looks. */
  private reach(c: Cloud): Rect { return { x: c.x - 28, y: c.y - 21, w: 56, h: 42 }; }
  /** The cloud somebody at this place would breathe in. For automated tests. */
  at(r: Rect) { return this.clouds.find(c => c.t < c.ms && hits(r, this.reach(c))); }

  step(dt: number) {
    const { player } = this.s;
    for (const c of this.clouds) {
      c.t += dt;
      if (c.t > OPEN * 0.6 && c.t < c.ms && hits(this.reach(c), player.rect)) player.hurt(1, c.x);
      if (c.t > c.ms + FADE) c.img.destroy();
    }
    this.clouds = this.clouds.filter(c => c.img.active);
    for (const r of this.roots) {
      const before = r.t;
      r.t += dt;
      if (before <= 0 && r.t > 0) { r.x = r.where(); sfx('root-crack', r.x); }
      if (before < CRACK && r.t >= CRACK) { this.s.burst(r.x, r.y, 9, 0x6b5a45, 190); this.s.shake(2, 110); sfx('root-burst', r.x); }
      if (r.t > CRACK + 20 && r.t < CRACK + BURST + STAND && hits({ x: r.x - 13, y: r.y - 50, w: 26, h: 50 }, player.rect)) player.hurt(1, r.x);
      if (r.t > CRACK + BURST + STAND + SINK) r.img.destroy();
    }
    this.roots = this.roots.filter(r => r.img.active);
    for (const f of this.fires) {
      const before = f.t, r = { x: f.x - 50, y: f.y - 34, w: 100, h: 36 };
      f.t += dt;
      if (f.t < SPLASH + BURN) {
        this.clearAir(r);
        if (Math.floor(before / BITE) !== Math.floor(f.t / BITE)) for (const e of [...this.s.enemies]) if (!e.dead && hits(r, e.rect)) e.burn();
      }
      if (f.t > SPLASH + BURN + OUT) f.img.destroy();
    }
    this.fires = this.fires.filter(f => f.img.active);
    for (const b of this.blows) if ((b.t += dt) > BLOWS[b.tag]) b.img.destroy();
    this.blows = this.blows.filter(b => b.img.active);
  }
  draw() {
    for (const c of this.clouds) setPose(c.img, c.t < OPEN ? ['open', c.t / OPEN] : c.t < c.ms ? ['hang', (c.t / 840) % 1] : ['fade', (c.t - c.ms) / FADE], c.x, c.y, 1);
    for (const f of this.fires) setPose(f.img, f.t < SPLASH ? ['splash', f.t / SPLASH] : f.t < SPLASH + BURN ? ['burn', (f.t / 640) % 1] : ['out', (f.t - SPLASH - BURN) / OUT], f.x, f.y, 1);
    for (const { x, y, t, img } of this.roots) {
      const up = t - CRACK;
      if (t > 0) setPose(img.setVisible(true), up < 0 ? ['crack', t / CRACK] : up < BURST ? ['burst', up / BURST] : up < BURST + STAND ? ['stay', (up - BURST) / STAND] : ['sink', (up - BURST - STAND) / SINK], x, y, 1);
    }
    for (const b of this.blows) setPose(b.img, [b.tag, b.t / BLOWS[b.tag]], b.x, b.y, 1);
  }
  destroy() { for (const o of [...this.clouds, ...this.roots, ...this.fires, ...this.blows]) o.img.destroy(); this.clouds = []; this.roots = []; this.fires = []; this.blows = []; }
}
