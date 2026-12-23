// What every enemy has in common: health, warnings, being hit, and dying.
import type Phaser from 'phaser';
import type { GameScene } from './scene';
import type { Kind } from './areas/area';
import type { ClipId } from './sound/clips';
import type { TuneId } from './sound/tunes';
import type { Call } from './story';
import { T } from './tuning';
import { Body } from './body';
import { TILE, approach, type Rect } from './geom';
import { sfx } from './sfx';
import { addSprite, setFlash, setPose, type Pose, type Sheet } from './art';

// In the art, glowing orange always means "about to attack".
export const TELL = 0xff8a3c;

export abstract class Enemy {
  readonly body: Body;
  readonly maxHp: number;
  /** Its name in the save file, and the scrap it pays the first time it falls. */
  id = '';
  worth = 0;
  state = 'idle';
  t = 0;
  facing = -1;
  dead = false;
  readonly flies: boolean = false;
  protected flash = 0;
  protected stun = 0;
  protected stride = 0; // px walked, drives walk cycles
  protected tint = 0xffffff;
  /** So big that it only lights up when it is hit, instead of turning white. */
  protected readonly big: boolean = false;
  protected deathMs = 450;
  /** Whether what is left of it stays where it fell, and px from there up to the point its picture hangs by. */
  readonly remains: boolean = false;
  readonly lies: number = 0;
  /** What the blade meets when it hits. */
  protected readonly skin: 'flesh' | 'metal' | 'plant' = 'flesh';
  /** px between two steps that shake the ground, for those who are heavy enough. */
  protected readonly tread: number = 0;
  private dropping = false;
  private landing = 0; // the floor it drops in on
  protected readonly sprite: Phaser.GameObjects.Image;

  constructor(
    protected scene: GameScene, private readonly kind: Kind | 'boss' | 'bud', x: number, floor: number, readonly w: number, readonly h: number,
    public hp: number, protected minX: number, protected maxX: number,
    sheet: Sheet = kind as Sheet, first: Pose = ['death', 0],
  ) {
    this.maxHp = hp;
    this.body = new Body(x - w / 2, floor - h, w, h);
    this.sprite = addSprite(scene, sheet, first, 2.3);
  }
  get rect(): Rect { return { x: this.body.x, y: this.body.y, w: this.w, h: this.h }; }
  /** The middle of whatever a blow hits. */
  protected get wound() { const r = this.rect; return { x: r.x + r.w / 2, y: r.y + r.h / 2 }; }
  get cx() { return this.body.cx; }
  get cy() { return this.body.cy; }
  get feet() { return this.body.feet; }
  /** The floor it belongs to. */
  get base() { return this.feet; }
  /** Out of the blade's reach: on a ceiling. */
  get high() { return false; }
  /** Where its health is shown. */
  get bar() { return this.body.y - 34; }
  /** Whether something that comes flying in this direction bounces off. */
  guarded(_dir: number) { return false; }
  protected get toPlayer() { return this.scene.player.cx - this.cx; }
  protected set(state: string) { this.state = state; this.t = 0; }
  protected face() { this.facing = this.toPlayer < 0 ? -1 : 1; }
  protected sees(rangeX: number, rangeY = 90) {
    const p = this.scene.player, seen = p.state !== 'dead' && Math.abs(this.toPlayer) < rangeX && Math.abs(p.cy - this.cy) < rangeY;
    if (seen) this.noticed = this.scene.clock;
    return seen;
  }
  private noticed = -Infinity;
  /** Whether it is after the hero right now. */
  get alert() { return this.scene.clock - this.noticed < 600; }
  private scalded = 0;
  /** Steam and sparks hurt enemies too, but only while they are after the hero. Nobody walks into them on patrol. */
  touchJet(x: number) {
    const now = this.scene.clock;
    if (now < this.scalded || now - this.noticed > 1500) return;
    this.scalded = now + 1500;
    this.pierce(4, this.cx < x ? -1 : 1, 120);
  }
  /** A scratch that does not interrupt it. */
  graze(damage: number, dir: number) {
    this.hp -= damage;
    this.flash = 90;
    this.scene.burst(this.wound.x, this.wound.y, 5, 0xffd9a0, 150, dir);
    sfx(`hit-${this.skin}`, this.cx, 0.7);
    if (this.hp <= 0) this.die(dir);
  }
  /** Standing in fire: a bite every now and then. */
  burn() { this.graze(1, 0); }
  /** Damage that armour does not stop: steam, sparks and explosions. */
  pierce(damage: number, dir: number, knock: number) { this.takeHit(damage, dir, knock, false); }
  /** A blow with the hammer. */
  smash(damage: number, dir: number, knock: number) { this.takeHit(damage, dir, knock, true); }
  /** Knocked by a magpie's charge that someone sent back. */
  jolt() { /* most are dead by now */ }
  /** Start a warning. Never more than two at a time, so every attack can be read. */
  protected tell(state: string) {
    if (this.scene.enemies.filter(e => e !== this && !e.dead && e.state.startsWith('tell')).length > 1) return;
    this.face(); this.body.vx = 0; this.set(state);
    sfx('tell', this.cx);
    if (this.kind !== 'boss') sfx(`${this.kind}-tell`, this.cx);
  }

  destroy() { this.sprite.destroy(); }
  /** Drop in from above, for enemies that join a fight. */
  arrive() {
    const { grid } = this.scene.world, clear = () => [2, this.w - 2].every(x => !grid.solid(this.body.x + x, this.body.y - 9));
    this.landing = this.feet;
    for (let i = 0; i < 22 && clear(); i++) this.body.y -= 8;
    this.dropping = true;
    this.face();
  }

  protected abstract think(dt: number): void;
  protected abstract pose(): Pose;

  update(dt: number) {
    this.t += dt;
    this.flash -= dt;
    const steps = this.tread && Math.floor(this.stride / this.tread);
    this.stride += Math.abs(this.body.vx) * dt / 1000;
    if (this.tread && this.body.down && Math.floor(this.stride / this.tread) > steps) sfx('thud', this.cx, 0.35);
    if (this.dropping) {
      this.body.drop = this.feet < this.landing - 16 ? 50 : 0; // past any platforms on the way
      if (this.body.down) {
        this.dropping = false;
        this.set('idle');
        this.scene.burst(this.cx, this.feet, 10, 0x777a80, 40 + this.w * 2.4);
        if (this.w > 40) this.scene.shake(this.h > 60 ? 5 : 2, 160);
        sfx('thud', this.cx, this.h > 60 ? 1 : 0.5);
      }
    } else if (this.stun > 0) {
      this.stun -= dt;
      this.body.vx = approach(this.body.vx, 0, 500 * dt / 1000);
    } else this.think(dt);
    this.body.vy = Math.min(T.maxFall, this.body.vy + T.gravity * dt / 1000);
    // Never leave the assigned stretch of floor, even when knocked back.
    if ((this.body.x <= this.minX && this.body.vx < 0) || (this.body.x + this.w >= this.maxX && this.body.vx > 0)) this.body.vx = 0;
  }

  takeHit(damage: number, dir: number, knock: number, _melee: boolean) {
    this.hp -= damage;
    this.flash = 90;
    this.scene.burst(this.wound.x - dir * this.w / 3, this.wound.y, 6, 0xffd9a0, 180, dir);
    sfx(`hit-${this.skin}`, this.cx);
    if (this.hp <= 0) this.die(dir);
    else this.stagger(dir, knock);
  }
  protected stagger(dir: number, knock: number) {
    this.stun = 230;
    this.body.vx = dir * knock;
    this.set('idle');
  }
  protected die(dir: number) {
    this.dead = true;
    this.scene.burst(this.cx, this.cy, 18, 0x9aa0a6, 240, dir);
    this.scene.shake(4, 140);
    sfx(`${this.kind}-die`, this.cx);
    this.scene.foeDied(this, this.sprite, this.deathMs);
  }
  /** What is seen of it from then on: `k` goes from 0 to 1 while it falls, and stays there. */
  corpse(k: number): Pose { return this.remains && k >= 1 ? ['wreck', 0] : ['death', k]; }
  /** Looping progress for idle animations. */
  protected loop(ms: number) { return (this.scene.clock / ms) % 1; }
  draw() {
    setPose(this.sprite, this.pose(), this.cx, this.feet, this.facing);
    this.paint(this.state.startsWith('tell') ? 2.55 : 2.3); // the hero never hides a warning
  }
  /** Its colour right now, and how far in front it is. */
  protected paint(depth: number, img = this.sprite) { setFlash(img, this.flash > 0, this.tint, this.big); img.setDepth(depth); }
}

/** A boss. It has a name over a big health bar and a tune of its own, and gets angry at half health. */
export abstract class Titan extends Enemy {
  abstract readonly title: string;
  abstract readonly tune: TuneId;
  /** What Ada says when it comes, when it has fallen, and to somebody who meets it for the third time. */
  abstract readonly calls: readonly [met: Call, beaten?: Call, stuck?: Call];
  /** There is a better moment for that than when it wakes. Then it has to call `scene.greet` itself. */
  readonly later: boolean = false;
  get angry() { return this.hp < this.maxHp / 2; }
  /** The noise it makes all the time: which one, how loud, how fast. */
  get hum(): [id: ClipId, gain: number, speed: number] | null { return null; }
  protected readonly big = true;
  protected stagger() { /* never interrupted */ }
}

/** The underside of the ceiling over a place. */
export function ceiling(s: GameScene, x: number, floor: number) {
  let y = floor - TILE;
  while (y > floor - 14 * TILE && !s.solidAt(x, y - 1)) y -= TILE;
  return y;
}
