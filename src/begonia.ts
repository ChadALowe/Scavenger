// The boss of the Glasshouse: the gardener's begonias, which have outgrown their pot.
import type Phaser from 'phaser';
import type { GameScene } from './scene';
import { Enemy, Titan } from './enemy';
import { TILE, approach, clamp, hits, type Rect } from './geom';
import { sfx } from './sfx';
import { addSprite, setFlash, setPose, type Pose } from './art';

interface Point { x: number; y: number }
const REACH = 228;     // px from where its stem begins that a head can bite
const COST = 8;        // what losing a head costs the plant
/** Where the stems begin, px from the middle of the pot's base. The great blossom's, then those of the heads in the order they grow. */
const TOP = [0, -84] as const, ROOTS = [[-20, -76], [21, -75], [-36, -60], [37, -58]] as const;
/** Where the heads like to be, from the same place. */
const HOMES = [[-92, -112], [92, -120], [-146, -72], [146, -76]] as const;
const RAD = Math.PI / 180;

/** A stem from the plant to a flower, drawn as a row of slices along a curve. The flower can be anywhere. */
class Stem {
  private readonly dark: Phaser.GameObjects.Image[] = [];
  private readonly flesh: Phaser.GameObjects.Image[] = [];
  constructor(private scene: GameScene, private thick: number) {}
  /** It leaves `from` towards `out` and arrives at `to` looking along `into`, both in degrees above the horizon to the right. */
  draw(from: Point, out: number, to: Point, into: number, dry: boolean) {
    const far = Math.hypot(to.x - from.x, to.y - from.y), k = clamp(far * 0.55, 8, 90);
    const a = { x: from.x + Math.cos(out * RAD) * k, y: from.y - Math.sin(out * RAD) * k }, b = { x: to.x - Math.cos(into * RAD) * k, y: to.y + Math.sin(into * RAD) * k };
    const n = Math.max(2, Math.ceil((far + k * 0.5) / 5.5));
    for (let i = 0; i < Math.max(n, this.flesh.length); i++) {
      if (i >= n) { this.dark[i].setVisible(false); this.flesh[i].setVisible(false); continue; }
      if (!this.flesh[i]) { this.dark.push(addSprite(this.scene, 'begonia-head', ['stem', 0], 2.24)); this.flesh.push(addSprite(this.scene, 'begonia-head', ['stem', 0], 2.25)); }
      const t = i / (n - 1), u = 1 - t, x = u * u * u * from.x + 3 * u * u * t * a.x + 3 * u * t * t * b.x + t * t * t * to.x, y = u * u * u * from.y + 3 * u * u * t * a.y + 3 * u * t * t * b.y + t * t * t * to.y;
      const r = clamp(Math.round(this.thick - 3.4 * t), 3, 8) - 3, row = dry ? 12 : i % 7 === 3 ? 6 : 0; // a red knot now and then
      const at = (frame: number): Pose => ['stem', (frame + 0.5) / 28];
      setPose(this.dark[i].setVisible(true), at(18 + r), x, y, 1);
      setPose(this.flesh[i].setVisible(true), at(row + r), x, y, 1);
    }
  }
  destroy() { for (const o of [...this.dark, ...this.flesh]) o.destroy(); }
}

/** The picture for a direction, out of `n` that start at `first` degrees and go down by 30. */
const turned = (tag: string, degrees: number, first: number, n: number): Pose => [tag, (clamp(Math.round((first - degrees) / 30), 0, n - 1) + 0.5) / n];

/** One of its heads. It bites whoever comes close and spits at whoever does not, and it has to be cut off first. */
export class Bud extends Enemy {
  protected readonly skin = 'plant';
  protected deathMs = 500;
  readonly lies = 15;
  /** The end of its stem, and the direction it looks in: degrees above the horizon, in front of it. */
  readonly neck: Point;
  tilt = 60;
  private goal: Point = { x: 0, y: 0 };
  constructor(s: GameScene, private plant: Begonia, readonly place: number) {
    super(s, 'bud', plant.cx + ROOTS[place][0], plant.feet + ROOTS[place][1], 34, 34, 8, -Infinity, Infinity, 'begonia-head', ['sprout', 0]);
    this.neck = this.root;
    this.state = 'grow';
    this.facing = Math.sign(ROOTS[place][0]);
    sfx('bud-grow', this.cx);
  }
  get root(): Point { return { x: this.plant.cx + ROOTS[this.place][0], y: this.plant.feet + ROOTS[this.place][1] }; }
  get bar() { return this.body.y - 12; }
  get base() { return this.plant.feet; }
  /** Whether it hangs about, waiting for its turn. */
  get free() { return this.state === 'hover' && this.t > 250 && this.stun <= 0; }
  /** Whether the hero is close enough to be bitten. */
  get near() { const { player: p } = this.scene, r = this.root; return Math.hypot(p.cx - r.x, p.cy - r.y) < REACH + 14; }
  attack(spit: boolean) { this.tell(spit ? 'tellSpit' : 'tellBite'); }

  update(dt: number) {
    this.t += dt; this.flash -= dt; this.stun -= dt;
    if (this.stun <= 0) this.think(dt);
    const { body, neck, facing, tilt } = this;
    body.vx = body.vy = 0; body.drop = 1000; // it goes where its stem goes
    body.x = neck.x + facing * Math.cos(tilt * RAD) * 13 - this.w / 2; body.y = neck.y - Math.sin(tilt * RAD) * 13 - this.h / 2;
  }
  private look(dt: number, quick = 140) {
    const p = this.scene.player, dx = p.cx - this.neck.x, dy = this.neck.y - (p.cy + 4);
    if (Math.abs(dx) > 14) this.facing = dx < 0 ? -1 : 1;
    this.tilt += (clamp(Math.atan2(dy, Math.max(12, Math.abs(dx))) / RAD, -82, 60) - this.tilt) * (1 - Math.exp(-dt / quick));
  }
  private drift(dt: number, x: number, y: number, slow: number) { const k = 1 - Math.exp(-dt / slow); this.neck.x += (x - this.neck.x) * k; this.neck.y += (y - this.neck.y) * k; }
  protected think(dt: number) {
    const { scene, plant, place, neck, t } = this, p = scene.player, clock = scene.clock, quick = plant.angry ? 0.82 : 1;
    // It leans over to where the hero is, and never hangs quite still.
    const lean = clamp((p.cx - plant.cx) * 0.3, -46, 46), [hx, hy] = HOMES[place];
    const x = plant.cx + hx + lean + Math.sin(clock / 530 + place * 1.9) * 9, y = plant.feet + hy + Math.sin(clock / 410 + place * 2.3) * 7;
    switch (this.state) {
      case 'grow': this.drift(dt, x, y, 330); this.look(dt, 300); if (t > 900) this.set('hover'); break;
      case 'hover': this.sees(REACH + 120, 300); this.drift(dt, x, y, 260); this.look(dt); break;
      case 'tellBite': {
        this.drift(dt, x - this.facing * 20, y - 16, 150); this.look(dt, 90);
        if (t < 520 * quick) break;
        const { root } = this, a = Math.atan2(p.cy + 6 - neck.y, p.cx - neck.x);
        let far = Math.hypot(p.cx - neck.x, p.cy + 6 - neck.y) + 14;
        const end = () => ({ x: neck.x + Math.cos(a) * far, y: Math.min(plant.feet - 14, neck.y + Math.sin(a) * far) });
        while (far > 20 && Math.hypot(end().x - root.x, end().y - root.y) > REACH) far -= 6;
        this.goal = end();
        this.set('bite');
        sfx('bud-bite', this.cx);
        break;
      }
      case 'bite': {
        const dx = this.goal.x - neck.x, dy = this.goal.y - neck.y, d = Math.hypot(dx, dy), go = 640 * dt / 1000;
        if (hits(this.rect, p.rect)) p.hurt(1, this.cx);
        if (d > go) { neck.x += dx / d * go; neck.y += dy / d * go; break; }
        neck.x = this.goal.x; neck.y = this.goal.y;
        scene.burst(this.cx, this.cy, 5, 0xc8564c, 110);
        sfx('bud-snap', this.cx);
        this.set('stuck');
        break;
      }
      case 'stuck': if (t > 760 * quick) this.set('hover'); break;
      case 'tellSpit': this.drift(dt, x, y - 12, 150); this.look(dt, 90); if (t > 560 * quick) { this.spit(); this.set('spit'); } break;
      case 'spit': if (t > 260) this.set('hover'); break;
    }
  }
  private spit() {
    const p = this.scene.player, g = 620, x = this.cx, y = this.cy, n = this.plant.angry ? 2 : 1;
    for (let i = 0; i < n; i++) { // one to where the hero is, one to where the hero is going
      const air = 0.95 + i * 0.2, to = p.cx + i * (p.body.vx * 0.6 + (Math.abs(p.body.vx) < 40 ? this.facing * 60 : 0));
      this.scene.fire({ x, y, w: 12, h: 12, vx: clamp((to - x) / air, -440, 440), vy: (p.body.feet - 8 - y) / air - g * air / 2, g, friendly: false, damage: 1, life: 4000, kind: 'spore', owner: this });
    }
    sfx('spitter-spit', x);
  }
  burn() { this.graze(2, 0); } // dry leaves
  /** A good hit makes it forget what it was about to do. */
  protected stagger(dir: number, knock: number) {
    this.stun = 150;
    this.neck.x += dir * clamp(knock * 0.08, 4, 14);
    if (this.state.startsWith('tell')) this.set('hover'); else if (this.state === 'bite') this.set('stuck');
  }
  protected die(dir: number) { super.die(dir); this.plant.lost(this); }
  /** The whole plant has died. */
  wilt() { this.dead = true; this.scene.foeDied(this, this.sprite, this.deathMs); }
  corpse(): Pose { return turned('dead', 15, 75, 6); }
  protected pose(): Pose {
    const { state, t, tilt } = this;
    if (state === 'grow' && t < 620) return ['sprout', t / 620];
    const tag = state.startsWith('tell') ? 'tell' : state === 'bite' || state === 'spit' ? 'bite' : state === 'stuck' ? 'shut' : 'rest';
    return turned(tag, tilt, 75, 6);
  }
  draw() {
    const { sprite, neck } = this;
    setPose(sprite, this.pose(), neck.x, neck.y, this.facing);
    this.paint(this.state.startsWith('tell') ? 2.55 : 2.34);
  }
}

/** A stem somebody has cut: it dries up and draws back. */
interface Stump { stem: Stem; from: Point; out: number; to: Point; into: number; t: number }
/** ms of what the plant does. */
const MS = { wake: 960, tellRoots: 520, roots: 260, tellSwell: 900, limp: 4600, rouse: 800 };

/**
 * It stands in the middle and cannot be hurt through its pot. Its heads do the biting. When the last one is cut off, the great blossom sinks
 * down and opens: that is its heart. Roots come up through the floor, but not through the plant stands.
 */
export class Begonia extends Titan {
  readonly title = 'The begonias';
  readonly tune = 'begonias';
  readonly calls = ['begonias', 'sorry', 'begonias2'] as const;
  worth = 30;
  readonly remains = true;
  protected readonly skin = 'plant';
  protected deathMs = 720;
  private buds: Bud[] = [];
  private stems: (Stem | undefined)[] = [];
  private stumps: Stump[] = [];
  private readonly trunk: Stem;
  private readonly blossom: Phaser.GameObjects.Image;
  private readonly crown: Point;  // the end of the great blossom's stem
  private slant = 90;             // the direction it looks in, for the side it hangs to
  private side = 1;
  private bloom = 0;              // 0 closed, 1 open
  private wait = 900;             // ms until the next head attacks
  private dig = 4200;             // ms until the next roots
  private last = -1;              // the head that attacked last
  private raged = false;
  private drawn = 0;              // game time of the last picture
  constructor(s: GameScene, x: number, f: number, a: number, b: number) {
    super(s, 'begonia', x, f - 4 * TILE, 84, 62, 110, a, b); // it stood on the gallery
    this.trunk = new Stem(s, 8);
    this.crown = { x: this.cx, y: this.feet + TOP[1] };
    this.blossom = addSprite(s, 'begonia-head', ['bud', 0], 2.33).setVisible(false);
    this.facing = 1; // it looks both ways at once, and its label can be read
    this.state = 'fall';
    sfx('begonia-crack', x);
  }
  protected face() { /* see above */ }
  /** Its heart is open. */
  get open() { return this.state === 'limp' && this.bloom > 0.7; }
  private get heart(): Rect { const x = this.crown.x + this.side * 14, y = this.crown.y + 4; return { x: x - 30, y: y - 28, w: 60, h: 58 }; }
  get rect(): Rect { return this.open ? this.heart : super.rect; }
  private get quick() { return this.angry ? 0.72 : 1; }

  protected think(dt: number) {
    const { scene, t } = this, p = scene.player;
    this.body.vx = 0;
    if (this.angry && !this.raged) { this.raged = true; this.dig = Math.min(this.dig, 1200); sfx('begonia-angry', this.cx); scene.shake(4, 300); }
    switch (this.state) {
      case 'fall':
        if (!this.body.down || t < 100) break;
        scene.shake(8, 320);
        scene.burst(this.cx, this.feet - 10, 26, 0xb5643c, 240);
        sfx('begonia-pot', this.cx);
        this.set('wake');
        break;
      case 'wake': if (t > MS.wake) this.grown(); break;
      case 'idle':
        this.poise(dt, this.cx + Math.sin(scene.clock / 900) * 10, this.feet - 158 + Math.sin(scene.clock / 700) * 4, 90, 0, 320);
        if (p.state === 'dead') break;
        if (!this.buds.length) { if (t > 350) this.droop(); break; }
        this.wait -= dt; this.dig -= dt;
        if (this.dig > 0) { this.direct(); break; }
        this.tell(this.angry && scene.rng() < 0.5 ? 'tellSwell' : 'tellRoots'); // unless two heads are about to do something
        if ((this.state as string) !== 'idle') { this.dig = (this.angry ? 5200 : 6400) + scene.rng() * 1400; this.wait = Math.max(this.wait, 700); }
        break;
      case 'tellRoots': this.poise(dt, this.cx, this.feet - 162, 90, 0, 320); if (t > MS.tellRoots) { this.reach(); this.set('roots'); } break;
      case 'roots': if (t > MS.roots) this.set('idle'); break;
      case 'tellSwell':
        this.poise(dt, this.cx, this.feet - 166, 90, 0, 200);
        if (t > MS.tellSwell * this.quick) { this.pollen(); this.set('idle'); }
        break;
      case 'limp':
        this.poise(dt, this.cx + this.side * 74, this.feet - 38, -28, t > 380 ? 1 : 0, 170);
        if (t > MS.limp * (this.angry ? 0.88 : 1)) { this.set('rouse'); sfx('begonia-rouse', this.cx); }
        break;
      case 'rouse':
        this.poise(dt, this.cx, this.feet - 158, 90, 0, 240);
        if (t > MS.rouse) this.grown();
        break;
    }
  }
  /** Move the great blossom towards a place and a direction, opening or closing. */
  private poise(dt: number, x: number, y: number, slant: number, bloom: number, slow: number) {
    const k = 1 - Math.exp(-dt / slow);
    this.crown.x += (x - this.crown.x) * k; this.crown.y += (y - this.crown.y) * k;
    this.slant += (slant - this.slant) * k;
    this.bloom = approach(this.bloom, bloom, dt / 420);
  }
  /** Out come the heads: two, and two more when it is angry. */
  private grown() {
    this.set('idle');
    for (let i = 0; i < (this.angry ? 4 : 2); i++) { const bud = new Bud(this.scene, this, i); this.buds.push(bud); this.scene.enemies.push(bud); }
    this.wait = 1300;
  }
  /** The heads take turns. */
  private direct() {
    if (this.wait > 0) return;
    const free = this.buds.filter(b => b.free), next = free.find(b => b.place > this.last && b.near) ?? free.find(b => b.near) ?? free.find(b => b.place > this.last) ?? free[0];
    if (!next) return;
    this.last = next.place === (this.angry ? 3 : 1) ? -1 : next.place;
    this.wait = (this.angry ? 780 : 1250) + this.scene.rng() * 350;
    next.attack(!next.near);
  }
  /** Roots: three under the hero, one after the other, or a row of them running outwards. */
  private reach() {
    const { scene, minX, maxX, feet } = this, p = scene.player, row = this.angry && scene.rng() < 0.5, n = this.angry ? 5 : 3, side = p.cx < this.cx ? -1 : 1;
    for (let i = 0; i < n; i++) scene.hazards.root(row ? () => this.cx + side * (72 + i * 46) : () => clamp(p.cx + p.body.vx * 0.12, minX + 10, maxX - 10), feet, row ? i * 130 : i * 380);
  }
  /** Pollen from the great blossom: five pods that come down all over the room. */
  private pollen() {
    const { x, y } = this.crown, { scene } = this, g = 420;
    for (let i = 0; i < 5; i++) {
      const to = i === 2 ? scene.player.cx : this.cx + (i - 2) * 122 + (scene.rng() - 0.5) * 40, air = 1.35 + i % 2 * 0.25;
      scene.fire({ x, y: y - 30, w: 12, h: 12, vx: (to - x) / air, vy: (this.feet - 8 - y + 30) / air - g * air / 2, g, friendly: false, damage: 1, life: 5000, kind: 'spore', owner: this });
    }
    sfx('spitter-spit', this.cx); sfx('puff', this.cx);
  }
  private droop() {
    this.side = this.toPlayer < 0 ? -1 : 1;
    this.set('limp');
    sfx('begonia-open', this.cx);
  }
  /** One of its heads has been cut off. */
  lost(bud: Bud) {
    const i = bud.place, stem = this.stems[i];
    this.buds = this.buds.filter(b => b !== bud);
    if (stem) { this.stumps.push({ stem, from: bud.root, out: this.lean(i), to: { ...bud.neck }, into: bud.facing > 0 ? bud.tilt : 180 - bud.tilt, t: 0 }); this.stems[i] = undefined; }
    if (this.dead) return;
    this.hp = Math.max(1, this.hp - COST); // the last blow has to go to its heart
    this.flash = 120;
  }
  private lean(i: number) { return ROOTS[i][0] < 0 ? 180 - (i > 1 ? 18 : 48) : i > 1 ? 18 : 48; }

  takeHit(damage: number, dir: number, knock: number, melee: boolean) {
    if (this.open) { super.takeHit(damage, dir, knock, melee); return; }
    sfx('begonia-clay', this.cx);
    this.scene.burst(this.cx - dir * 40, this.scene.player.cy + 6, 5, 0xb5643c, 150, -dir);
    if (melee) this.scene.player.body.vx = -dir * 130; // bounces off the pot
  }
  /** Some of it goes through the pot. */
  pierce(damage: number, dir: number, knock: number) { super.takeHit(this.open ? damage : damage / 2, dir, knock, false); }
  smash(damage: number, dir: number, knock: number) { super.takeHit(this.open ? damage : damage / 3, dir, knock, true); }
  burn() { this.graze(this.open ? 2 : 1, 0); }

  protected die(dir: number) {
    const { scene } = this;
    super.die(dir);
    for (const b of [...this.buds]) { b.wilt(); this.lost(b); }
    scene.shots = scene.shots.filter(s => s.friendly);
    scene.burst(this.crown.x, this.crown.y, 40, 0xc8564c, 320);
    scene.freeze(220);
    scene.shake(10, 600);
    this.stumps.push({ stem: this.trunk, from: { x: this.cx, y: this.feet + TOP[1] }, out: 90, to: { ...this.crown }, into: this.side > 0 ? this.slant : 180 - this.slant, t: 0 });
    scene.passers.push(new Withering(this.stumps, this.blossom, turned('gone', this.slant, 90, 5), this.side, this.feet - 32));
    scene.bossDied(this);
  }
  destroy() { super.destroy(); this.blossom.destroy(); this.trunk.destroy(); for (const s of this.stems) s?.destroy(); for (const s of this.stumps) s.stem.destroy(); }

  protected pose(): Pose {
    const { state, t } = this;
    this.tint = this.flash > 0 ? 0xffb8a4 : this.angry ? 0xffe0d4 : 0xffffff;
    switch (state) {
      case 'fall': return ['wake', 0];
      case 'wake': return ['wake', 0.125 + 0.875 * t / MS.wake];
      case 'tellRoots': return ['tellRoots', t / MS.tellRoots];
      case 'roots': return ['roots', t / MS.roots];
      case 'limp': return ['limp', (t / 570) % 1];
      default: return ['idle', this.loop(1020)];
    }
  }
  draw() {
    setPose(this.sprite, this.pose(), this.cx, this.feet, 1);
    setFlash(this.sprite, false, this.tint); // only the blossom flashes white: all of it at once would hurt the eyes
    this.sprite.setDepth(2.3);
    const { stems, scene, crown, blossom, slant, side, bloom, state } = this, grown = state !== 'fall' && state !== 'wake', into = side > 0 ? slant : 180 - slant;
    this.buds.forEach(b => { const i = b.place; (stems[i] ??= new Stem(scene, i > 1 ? 7 : 7.6)).draw(b.root, this.lean(i), b.neck, b.facing > 0 ? b.tilt : 180 - b.tilt, false); });
    this.stumps = this.stumps.filter(s => shrink(s, scene.clock - this.drawn)); this.drawn = scene.clock;
    blossom.setVisible(grown);
    if (!grown) return;
    this.trunk.draw({ x: this.cx, y: this.feet + TOP[1] }, 90, crown, into, false);
    setPose(blossom, state === 'tellSwell' ? ['swell', this.t / (MS.tellSwell * this.quick)] : turned(bloom < 0.35 ? 'bud' : bloom < 0.8 ? 'half' : 'open', slant, 90, 5), crown.x, crown.y, side);
    setFlash(blossom, this.flash > 0, this.angry ? 0xffe0d4 : 0xffffff);
  }
}

/** Draw a cut stem a little shorter each time. False once it is gone. */
function shrink(s: Stump, dt: number) {
  s.t += dt;
  const k = Math.max(0, 1 - s.t / 620);
  if (k <= 0) { s.stem.destroy(); return false; }
  s.stem.draw(s.from, s.out, { x: s.from.x + (s.to.x - s.from.x) * k, y: s.from.y + (s.to.y - s.from.y) * k + (1 - k) * 20 }, s.into, true);
  return true;
}

/** After its death: the stems dry up, and the great blossom falls. */
class Withering {
  private y: number;
  private vy = 0;
  private t = 0;
  private last = 0;
  constructor(private stumps: Stump[], private blossom: Phaser.GameObjects.Image, private look: Pose, private side: number, private floor: number) { this.y = blossom.y; }
  update(dt: number) { this.t += dt; this.vy += 700 * dt / 1000; this.y = Math.max(this.y, Math.min(this.floor, this.y + this.vy * dt / 1000)); return this.t < 1500; }
  draw() {
    this.stumps = this.stumps.filter(s => shrink(s, this.t - this.last)); this.last = this.t;
    setPose(this.blossom, this.look, this.blossom.x, this.y, this.side);
    setFlash(this.blossom, false);
    this.blossom.setAlpha(clamp(1 - (this.t - 420) / 500, 0, 1));
  }
  destroy() { this.blossom.destroy(); for (const s of this.stumps) s.stem.destroy(); }
}
