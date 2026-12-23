import type Phaser from 'phaser';
import type { GameScene, Shot } from './scene';
import { controls } from './controls';
import { COMBO, T, type Swing } from './tuning';
import { BOMBS, HAMMER, SCATTER, type Gear } from './weapons';
import { HERO, Mover, type State } from './mover';
import { TILE, approach, hits, type Rect } from './geom';
import { areaAt } from './level';
import { CRACKED_HITS } from './world';
import { sfx } from './sfx';
import { addSprite, setFlash, setPose, type Pose } from './art';

const { w: W, h: H } = HERO;
const CHARGE = 450, WIND = 4000, WIND_HITS = 4, MEND = 520; // ms, ms, hits, ms
/** What the ground of each area sounds like. Platforms are metal, except where people lived. */
const GROUND: Record<string, 'stone' | 'dirt' | 'wood' | 'metal'> = { metro: 'stone', street: 'dirt', hotel: 'wood', line: 'metal', glass: 'stone', scrapyard: 'dirt' };

export class Player extends Mover {
  hp: number;
  ammo: number;
  /** Field kits and firebombs left. */
  kits: number;
  bombs: number;
  /** Second Wind: health that can still be won back, ms left to do it, and blade hits so far. */
  pale = 0; paleFor = 0;
  private wins = 0;
  /** Breach Round: ms Shoot has been held, and shells already fired by the same press. */
  aim = 0;
  private spent = 0;
  private primed = 0;      // Slipstream: ms left in which the next swing is the heavy one
  private close = false;   // this dodge has slipped past something
  private grazed = new Set<object>(); // enemies cut by this dodge
  private plunged = false; // once per jump
  invuln = 0;
  private shotCd = 0;
  private inHand = 0;    // ms until the firebomb leaves it
  private combo = 0;
  private struck = new Set<object>();
  private swung = false;
  private chipped = false; // this swing has hit the scenery
  private landed = 0;    // ms left of the landing pose
  private gesture = { tag: 'shoot', ms: 0, t: 0 }; // what the arms do while the legs go on
  private stride = 0;    // px run, drives the run cycle so feet match speed
  private steps = 0;     // how often a foot has come down
  private readonly sprite: Phaser.GameObjects.Image;
  private readonly ghosts: Phaser.GameObjects.Image[];
  private wasGrounded = true;
  private stood = 0;     // ms on the ground without a break
  private late = 0;      // ms the hero was busy until just now: what was pressed since then still counts
  private fallSpeed = 0;
  private safe: { x: number; y: number };

  constructor(private scene: GameScene, x: number, floor: number) {
    super(scene.world.grid, controls, x, floor);
    this.hp = scene.stats.maxHp; this.ammo = scene.stats.maxAmmo; this.kits = scene.stats.kits; this.bombs = this.pockets;
    this.safe = { x, y: floor - H / 2 };
    this.ghosts = [0.32, 0.2, 0.1].map(a => addSprite(scene, 'hero', ['idle', 0], 2.4).setAlpha(a).setTint(0x72c2b0).setVisible(false));
    this.sprite = addSprite(scene, 'hero', ['idle', 0], 2.5);
  }

  destroy() { for (const o of [this.sprite, ...this.ghosts]) o.destroy(); }
  hide() { for (const o of [this.sprite, ...this.ghosts]) o.setVisible(false); }
  get rect(): Rect { return { x: this.body.x, y: this.body.y, w: W, h: H }; }
  private get swings(): Swing[] { return this.hammer ? HAMMER : COMBO; }
  get swing(): Swing { return this.swings[this.combo]; }
  private get last() { return this.combo === this.swings.length - 1; }
  /** What is in the hero's hands instead of the blade and the pistol. */
  get hammer() { return this.scene.save.heavy && this.scene.owns('hammer'); }
  get shotgun() { return this.scene.save.heavy && this.scene.owns('shotgun'); }
  /** Room for firebombs. */
  private get pockets() { return this.scene.owns('bombs') ? BOMBS.most : 0; }
  /** Change to the heavy weapons, or back. */
  private arm(heavy: boolean) {
    this.scene.save.heavy = heavy;
    if (this.state === 'attack') this.set('move');
    this.combo = 0;
    this.act('swap', 180);
    sfx('swap', this.cx);
  }
  /** A new weapon goes straight into the hand. */
  found(id: Gear) { if (id === 'bombs') this.bombs = BOMBS.most; else this.arm(true); }
  /** Level of an upgrade, 0 without it. */
  private has(id: string) { return this.scene.save.upgrades[id] ?? 0; }
  private load(n: number) { this.ammo = Math.min(this.scene.stats.maxAmmo, this.ammo + n); }
  /** Everything as good as new, at a camp. */
  refill() { const { stats } = this.scene; this.hp = stats.maxHp; this.ammo = stats.maxAmmo; this.kits = stats.kits; this.bombs = this.pockets; this.pale = 0; }
  /** Whether a camp has anything to offer. */
  get worn() { const { stats } = this.scene; return this.hp < stats.maxHp || this.ammo < stats.maxAmmo || this.kits < stats.kits || this.bombs < this.pockets; }
  /** Whether letting go of Shoot now fires the heavy round. */
  get charged() { return this.aim > CHARGE; }

  /** The blade's hit area, only while it can connect. */
  get blade(): Rect | null {
    const s = this.swing;
    if (this.state !== 'attack' || this.t < s.windup || this.t >= s.windup + s.active) return null;
    // Starts slightly behind the hero so enemies standing inside them still get hit.
    const w = s.reach + 20;
    return { x: this.facing > 0 ? this.cx - 8 : this.cx + 8 - w, y: this.cy - s.height / 2 - 4, w, h: s.height };
  }

  update(dt: number) {
    const v = this.body, ground = this.grounded;
    this.timers(dt);
    this.invuln = Math.max(0, this.invuln - dt);
    this.shotCd -= dt; this.landed -= dt; this.gesture.t += dt; this.primed -= dt;
    if ((this.paleFor -= dt) <= 0) this.pale = 0;
    if (this.inHand > 0 && (this.inHand -= dt) <= 0) this.release();
    this.stride += ground ? Math.abs(v.vx) * dt / 1000 : 0;
    const steps = Math.floor(this.stride / 42 + 0.4); // two to a run cycle
    if (steps > this.steps && this.state === 'move' && ground) this.step(0.75 + Math.random() * 0.25);
    this.steps = steps;

    if (ground) {
      this.plunged = false;
      if (!this.wasGrounded) {
        this.landed = this.fallSpeed > 200 ? 150 : 0;
        this.scene.burst(this.cx, this.cy + H / 2, 4, 0x777a80, 60);
        this.step(1.2);
        if (this.landed > 0) sfx('land', this.cx, Math.min(1.5, this.fallSpeed / 380));
      }
      const under = this.cy + H / 2 + 4, { world } = this.scene;
      if (this.scene.firmAt(this.cx - 26, under) && this.scene.firmAt(this.cx + 26, under) && !world.jets.some(j => hits(this.rect, j)))
        this.safe = { x: this.cx, y: this.cy };
    }
    this.wasGrounded = ground;
    this.stood = ground ? this.stood + dt : 0;
    this.fallSpeed = v.vy;

    if (this.state !== 'dead' && (this.scene.world.drowns(this.rect) || this.scene.world.spiked(this.rect))) {
      this.takeDamage(1);
      if (this.hp > 0) {
        this.body.place(this.safe.x, this.safe.y);
        this.invuln = T.hurtInvuln;
        this.set('move');
        controls.forget(); // or a last press in the air would jump or dodge right back in
      }
      return;
    }

    const { state, t } = this;
    switch (state) {
      case 'move': this.move(dt); this.start(); break;
      case 'attack': this.attack(dt); break;
      case 'dodge':
        this.graze(); this.dodge();
        if ((this.state as State) === 'move' && this.close && this.has('slip') > 1) { this.dodgeCd = 0; this.dodgesLeft = 1; }
        break;
      case 'plunge': this.plunge(); break;
      case 'mend':
        v.vx = approach(v.vx, 0, 1400 * dt / 1000);
        if (this.t < MEND) break;
        controls.take('use', MEND); // a nervous second tap does not cost another one
        this.kits--; this.hp = Math.min(this.scene.stats.maxHp, this.hp + 2); this.pale = 0;
        this.scene.burst(this.cx, this.cy, 10, 0x72c2b0, 110);
        sfx('mended', this.cx);
        this.set('move');
        break;
      case 'hurt':
        if (ground) v.vx = approach(v.vx, 0, 500 * dt / 1000);
        if (this.t > 240) { this.set('move'); this.tryJump(t + dt); }
        break;
      case 'dead': v.vx = approach(v.vx, 0, 400 * dt / 1000); break;
    }
    if (state !== 'move' && (this.state as State) === 'move') this.late = t + 2 * dt;
    this.charge(dt);
    if (this.state !== 'dodge' && this.state !== 'plunge') this.fall(dt);
  }

  protected onJump(wallSide: number) {
    if (wallSide) {
      this.scene.burst(this.cx + wallSide * 12, this.cy + 20, 4, 0x777a80, 60);
      this.plunged = false;
      if (this.has('kick')) this.dodgesLeft = 1;
    }
    this.step(1.2);
    sfx('jump', this.cx);
  }
  protected onDodge() {
    this.invuln = Math.max(this.invuln, T.dodgeInvuln);
    this.close = false; this.grazed.clear();
    sfx('dodge', this.cx);
  }
  /** A foot meets the ground. */
  private step(gain: number) {
    const area = areaAt(this.cx / TILE).id, ground = this.body.ledge ? (area === 'hotel' ? 'wood' : 'metal') : GROUND[area];
    sfx(`step-${ground}`, this.cx, gain);
  }

  /** Show the arms doing something. */
  private act(tag: string, ms: number) { this.gesture = { tag, ms, t: 0 }; }

  private start() {
    /** Buttons pressed in the middle of a swing, a dodge or a stumble are not lost, up to `most` ms. */
    const { late } = this, since = (window: number, most = 700) => Math.max(window, Math.min(most, late));
    this.late = 0;
    if (this.tryDodge(since(130, 300)) || this.gear()) return;
    if (this.has('plunge') && !this.plunged && !this.grounded && controls.held.down && controls.take('attack', 150)) {
      this.plunged = true;
      this.struck.clear(); this.chipped = false;
      this.unlock();
      this.set('plunge');
      sfx('plunge', this.cx);
      return;
    }
    if (controls.take('attack', since(150, 300))) { this.startSwing(this.primed > 0 ? this.swings.length - 1 : 0); return; }
    if (this.kits > 0 && this.grounded && !this.scene.bench && !this.scene.note && this.hp < this.scene.stats.maxHp && controls.take('use', since(150))) { this.set('mend'); sfx('mend', this.cx); return; }
    if (this.shotCd <= 0 && controls.take('shoot', since(this.shotgun ? 300 : 120))) this.shoot();
  }

  /** Change weapons or throw a firebomb, if asked to. These two go before the next swing, or they would never get their turn while Attack is held. */
  private gear() {
    if ((this.scene.owns('hammer') || this.scene.owns('shotgun')) && controls.take('swap', 700)) { this.arm(!this.scene.save.heavy); return true; }
    if (!this.pockets) return false;
    if (this.gesture.tag === 'throw' && this.gesture.t < this.gesture.ms) controls.take('bomb', 700); // a nervous second tap does not cost another one
    if (this.shotCd > 0 || !controls.take('bomb', 700)) return false;
    this.set('move');
    this.toss();
    return true;
  }

  /** Something leaves the barrel, `ahead` px in front of the hero. It starts further back, or it would miss an enemy the hero stands in. */
  private discharge(ahead: number, shot: Omit<Shot, 'x' | 'g' | 'friendly' | 'muzzle'>) {
    this.scene.fire({ ...shot, x: this.cx - this.facing * 8, g: 0, friendly: true, muzzle: this.cx + this.facing * ahead });
  }

  private shoot() {
    this.shotCd = T.shotCooldown;
    if (this.ammo <= 0) { sfx('empty', this.cx); this.scene.say(this.cx, this.cy - 48, 'EMPTY'); return; }
    if (this.shotgun) { this.scatter(); return; }
    this.ammo--; this.spent = 1;
    this.act('shoot', 170);
    this.body.vx -= this.facing * 70;
    this.discharge(24, {
      y: this.cy - 8, w: 12, h: 4, tall: 20, // low enough for hounds and crates
      vx: this.facing * T.shotSpeed, vy: 0, damage: T.shotDamage, life: 760, kind: 'bullet',
    });
    this.scene.shake(1.5, 60);
    sfx('shoot', this.cx);
  }

  /** Both barrels, or what is left. */
  private scatter() {
    const barrels = Math.min(2, this.ammo), n = barrels * SCATTER.pellets;
    this.ammo -= barrels; this.spent = barrels;
    this.shotCd = SCATTER.cooldown;
    this.act('shoot2', 320);
    this.body.vx -= this.facing * SCATTER.kick * barrels;
    for (let i = 0; i < n; i++) {
      const a = SCATTER.spread * (2 * i / (n - 1) - 1), speed = SCATTER.speed * (1 - (i * 5 % n) / n * 0.18); // so that they do not fly in one line
      this.discharge(22, {
        y: this.cy - 2, w: 6, h: 4, tall: 10, vx: this.facing * Math.cos(a) * speed, vy: Math.sin(a) * speed,
        damage: SCATTER.damage, life: SCATTER.life, kind: 'pellet',
      });
    }
    this.scene.shake(1 + barrels * 1.5, 130);
    sfx('scatter', this.cx, barrels > 1 ? 1 : 0.75);
  }

  private toss() {
    this.shotCd = 380;
    if (this.bombs <= 0) { sfx('empty', this.cx); this.scene.say(this.cx, this.cy - 48, 'NONE LEFT'); return; }
    this.bombs--;
    this.inHand = 60;
    this.act('throw', 240);
  }
  private release() {
    this.scene.fire({
      x: this.cx + this.facing * 8, y: this.cy - 18, w: 12, h: 12, vx: this.facing * BOMBS.vx + this.body.vx * 0.4, vy: BOMBS.vy + Math.min(0, this.body.vy * 0.3), g: BOMBS.g,
      friendly: true, damage: BOMBS.damage, life: 5000, kind: 'bottle',
    });
    sfx('toss', this.cx);
  }

  /** Breach Round: hold Shoot, then let go. Costs 3 shells, with the bullet that pressing Shoot has fired. */
  private charge(dt: number) {
    const ready = this.charged, cost = 3 - this.spent;
    if (this.has('breach') && controls.held.shoot && this.ammo >= cost && this.state !== 'hurt' && this.state !== 'dead') {
      this.aim += dt;
      if (!ready && this.charged) { sfx('ready', this.cx); this.scene.burst(this.cx + this.facing * 20, this.cy - 8, 6, 0xc8f0dc, 90); }
      return;
    }
    if (ready && ['attack', 'dodge', 'plunge'].includes(this.state)) return; // goes off as soon as both hands are free
    this.aim = this.spent = 0;
    if (!ready || this.state !== 'move' || this.ammo < cost) return;
    this.ammo -= cost;
    this.shotCd = T.shotCooldown * 1.5; this.act(this.shotgun ? 'shoot2' : 'shoot', this.shotgun ? 320 : 170);
    this.body.vx -= this.facing * 240;
    this.discharge(26, { y: this.cy - 6, w: 22, h: 10, tall: 26, vx: this.facing * 760, vy: 0, damage: 8, life: 685, kind: 'breach', struck: new Set() });
    this.scene.shake(5, 140);
    sfx('breach', this.cx);
  }

  /** Slipstream: a dodge cuts whoever it passes through. */
  private graze() {
    if (!this.has('slip')) return;
    for (const e of this.scene.enemies) if (!e.dead && !this.grazed.has(e) && hits(this.rect, e.rect)) {
      this.grazed.add(e);
      e.graze(2, this.facing);
      this.load(1);
    }
  }

  /** Down and attack in the air: blade first, until it meets someone or the ground. */
  private plunge() {
    const { body, scene } = this;
    body.vx = 0; body.vy = this.t < 70 ? -40 : 680;
    if (this.t < 70) return;
    const r = { x: this.cx - 20, y: body.feet - 14, w: 40, h: 36 };
    let hit = false;
    for (const e of scene.enemies) if (!e.dead && !this.struck.has(e) && hits(r, e.rect)) {
      hit = true;
      this.struck.add(e);
      e.pierce(4, Math.sign(e.cx - this.cx) || this.facing, 90);
      this.load(1);
      this.winBack();
    }
    if (scene.strike(r, this.facing)) hit = true;
    if (!hit && !this.grounded) return;
    scene.freeze(hit ? 80 : 30);
    scene.shake(hit ? 4 : 2, 120);
    if (hit) { body.vy = -330; body.vx = -this.facing * 60; this.invuln = Math.max(this.invuln, 160); } else { this.landed = 150; scene.burst(this.cx, body.feet, 8, 0x777a80, 110); }
    if (this.hammer && this.grounded) { scene.hazards.show('quake', this.cx, body.feet); sfx('slam', this.cx, 0.8); } else if (!hit) { sfx('land', this.cx, 1.5); sfx('stone', this.cx, 0.4); }
    this.set('move');
  }

  /** An attack went through the hero in the middle of a dodge. */
  private slipped() {
    this.close = true;
    const slip = this.has('slip') > 1, drum = this.has('drum') > 1;
    if (drum) this.load(2);
    if (slip) this.primed = 900;
    if (!slip && !drum) return;
    this.scene.burst(this.cx, this.cy, 7, 0xc8f0dc, 130);
    this.scene.freeze(35);
    sfx('close', this.cx);
  }

  private startSwing(i: number) {
    this.combo = i;
    this.primed = 0;
    if (controls.axis) this.facing = controls.axis;
    this.struck.clear();
    this.swung = this.chipped = false;
    this.set('attack');
  }

  private attack(dt: number) {
    const s = this.swing, v = this.body;
    if (this.grounded) v.vx = approach(v.vx, 0, 900 * dt / 1000);
    else this.steer(dt, 0.8);

    if (!this.swung && this.t >= s.windup) {
      this.swung = true;
      if (this.grounded) v.vx = this.facing * s.lunge;
      if (s.heavy) sfx('heave', this.cx); else sfx(this.last ? 'swing3' : this.combo ? 'swing2' : 'swing1', this.cx);
      if (s.heavy && this.last) this.quake();
      if (this.last && this.has('charge') && this.ammo > 0) this.ignite();
    }
    const blade = this.blade;
    if (blade) this.connect(blade, s);
    if (blade && !this.chipped && this.scene.strike(blade, this.facing, s.heavy ? CRACKED_HITS : 1)) { this.chipped = true; this.scene.freeze(s.stop * 0.6); }

    const recovering = this.t >= s.windup + s.active;
    // Dodge always gets you out. Jump and the next swing only work once the blade has passed.
    if ((this.t < s.windup || recovering) && this.tryDodge()) return;
    if (!recovering || this.gear()) return;
    if (this.coyote > 0 && this.tryJump(Math.min(this.t, this.stood))) { this.set('move'); return; } // but not one pressed in the air, long ago
    if (!this.last && this.t > s.windup + s.active + 50 && controls.take('attack', 260)) {
      this.startSwing(this.combo + 1);
      return;
    }
    if (this.t >= s.windup + s.active + s.recover) this.set('move');
  }

  /** The hammer comes down on the ground. */
  private quake() {
    const { scene, body } = this, x = this.cx + this.facing * 42;
    if (!this.grounded || !scene.firmAt(x, body.feet + 4)) return;
    scene.hazards.show('quake', x, body.feet);
    scene.shake(4, 160);
    sfx('slam', x);
  }

  /** Powder Charge: goes off when there is someone to hit. */
  private ignite() {
    const { scene } = this, r = { x: this.facing > 0 ? this.cx : this.cx - 98, y: this.cy - 42, w: 98, h: 72 };
    const near = scene.enemies.filter(e => !e.dead && hits(r, e.rect));
    if (!near.length) return;
    this.ammo--;
    scene.boom(this.cx + this.facing * 26, this.cy - 4, 'powder', this.facing);
    for (const e of near) e.pierce(4, this.facing, 180);
    scene.strike(r, this.facing, 3); scene.hazards.clearAir(r);
    scene.shake(6, 160);
    sfx('powder', this.cx + this.facing * 26);
  }

  private connect(blade: Rect, s: Swing) {
    for (const e of this.scene.enemies) {
      if (e.dead || this.struck.has(e) || !hits(blade, e.rect)) continue;
      this.struck.add(e);
      if (s.heavy) e.smash(s.damage, this.facing, s.knock); else e.takeHit(s.damage, this.facing, s.knock, true);
      for (let n = s.heavy ? 2 : 1; n > 0; n--) { this.load(1); this.winBack(); } // the hammer is slow, so every blow counts twice
      this.scene.freeze(s.stop);
      this.scene.shake(s.stop / 28, 110);
      if (!this.grounded) this.body.vy = Math.min(this.body.vy, -90); // brief hang on air hits
    }
    for (const p of this.scene.shots) {
      const sender = this.has('sender');
      if (p.friendly || (p.kind === 'wave' && sender < 2) || !hits(blade, { x: p.x - p.w / 2 - 6, y: p.y - p.h / 2 - 6, w: p.w + 12, h: p.h + 12 })) continue;
      if (s.heavy && p.kind !== 'canister') { p.life = 0; this.scene.burst(p.x, p.y, 8, 0xffffff, 160); sfx('clank', p.x); continue; } // too clumsy to aim with
      p.friendly = true;
      if (p.kind === 'canister') { p.vx = this.facing * 460; p.vy = 0; p.life = 900; this.scene.freeze(50); sfx('back', p.x); continue; }
      // A bullet goes back the way it came, to whoever fired it. Junk just flies off ahead.
      const speed = p.kind === 'bullet' ? -460 / (Math.hypot(p.vx, p.vy) || 1) : 0;
      if (speed) { p.vx *= speed; p.vy *= speed; } else { p.vx = this.facing * 460; p.vy = 0; }
      p.g = 0; p.damage = sender ? 6 : 4; p.life = 900;
      if ((sender || p.kind === 'glass') && p.kind !== 'wave') { p.homing = true; p.life = 1500; } // crystals belong to their lamp
      if (sender > 1) this.load(2);
      this.scene.freeze(70);
      this.scene.burst(p.x, p.y, 8, 0xffffff, 160);
      sfx('back', p.x);
    }
  }

  /** Second Wind: one more blade hit. */
  private winBack() {
    if (this.pale <= 0 || ++this.wins < WIND_HITS) return;
    this.wins = 0; this.pale--; this.hp++;
    this.scene.burst(this.cx, this.cy - 10, 8, 0xc8564c, 100);
    sfx('won', this.cx);
  }

  /** Returns true if the hit landed. */
  hurt(damage: number, fromX: number) {
    if (this.state === 'dodge' && this.invuln > 0 && !this.close) this.slipped();
    if (this.invuln > 0 || this.state === 'dead') return false;
    this.takeDamage(damage);
    const dir = this.cx < fromX ? -1 : 1;
    this.body.vx = dir * 190; this.body.vy = -170;
    this.unlock();
    if (this.hp > 0) this.set('hurt');
    return true;
  }

  private takeDamage(n: number) {
    this.hp = Math.max(0, this.hp - n);
    this.invuln = T.hurtInvuln;
    this.aim = this.primed = 0;
    if (this.has('wind')) { this.pale = n; this.paleFor = WIND; this.wins = 0; }
    this.scene.freeze(90);
    this.scene.shake(5, 180);
    this.scene.burst(this.cx, this.cy, 10, 0xe8504a, 170);
    sfx(this.hp > 0 ? 'hurt' : 'die', this.cx);
    if (this.hp <= 0) { this.set('dead'); this.scene.playerDied(); }
  }

  /** Animation tag and progress (0..1) for the current state. */
  private pose(): Pose {
    const v = this.body, s = this.swing;
    switch (this.state) {
      case 'dead': return ['death', this.t / 880];
      case 'hurt': return ['hurt', this.t / 240];
      case 'dodge': return ['dodge', this.t / T.dodgeTime];
      case 'plunge': return ['plunge', (this.scene.clock / 120) % 1];
      case 'mend': return ['land', 0];
      case 'attack': {
        // The first 2 frames are the windup, 3 for the hammer, and the next 2 the live blade, whatever the timings in tuning.ts.
        const w = s.heavy ? 3 : 2, n = s.heavy ? 8 : this.last ? 7 : 6, a = this.t - s.windup, r = a - s.active;
        const f = a < 0 ? w * this.t / s.windup : r < 0 ? w + 2 * a / s.active : w + 2 + (n - w - 2) * r / s.recover;
        return [`attack${this.combo + 1}`, Math.min(f, n - 0.01) / n];
      }
    }
    const { tag, ms, t } = this.gesture;
    if (t < ms) return [tag, t / ms];
    if (this.aim > 170 && this.grounded && Math.abs(v.vx) < 25) return [this.shotgun ? 'shoot2' : 'shoot', 0.9]; // takes aim
    if (this.sliding) return ['wall', (this.scene.clock / 240) % 1];
    if (!this.grounded && this.coyote < T.coyote - 40) {
      if (v.vy < -90) return ['jump', (this.scene.clock / 160) % 1];
      return v.vy < 90 ? ['apex', 0] : ['fall', (this.scene.clock / 160) % 1];
    }
    if (Math.abs(v.vx) > 25) return ['run', (this.stride / 84) % 1];
    if (this.landed > 0) return ['land', 1 - this.landed / 150];
    return ['idle', (this.scene.clock / 900) % 1];
  }

  draw() {
    const pose = this.pose(), y = this.body.y + H, f = this.facing, sheet = this.hammer ? 'hero-hammer' : 'hero';
    const blink = this.invuln > 0 && this.state !== 'dodge' && this.state !== 'dead' && Math.floor(this.invuln / 70) % 2 === 1;
    const flash = this.state === 'hurt' && this.t < 80;
    setPose(this.sprite, pose, this.cx, y, f, sheet);
    setFlash(this.sprite, flash);
    this.sprite.setVisible(true).setAlpha(blink && !flash ? 0.35 : 1);
    this.ghosts.forEach((g, i) => {
      g.setVisible(this.state === 'dodge');
      setPose(g, pose, this.cx - f * (i + 1) * 15, y, f, sheet);
    });
  }
}
