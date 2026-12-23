import Phaser from 'phaser';
import { controls } from './controls';
import { STEP, type Ledge } from './body';
import { AREAS, ARENA, CAMPS, WORLD, areaAt, gather, shift } from './level';
import type { Enemy, Titan } from './enemy';
import { Boss, spawn } from './enemies';
import type { Kind } from './areas/area';
import { Player } from './player';
import { TILE, clamp, hits, px, type Box, type Rect } from './geom';
import { Scenery, addProp, loadScenery } from './scenery';
import { Fixtures } from './fixtures';
import { Hazards } from './hazards';
import { CRACKED_HITS, World } from './world';
import { T, toggleTuningPanel } from './tuning';
import { isMuted, sfx, toggleMute } from './sfx';
import { Score } from './score';
import { POCKET, UPRIGHT, VIEW } from './view';
import { Campfire, addSprite, loadArt, setPose, type Pose, type Sheet } from './art';
import { SAVE_KEY, fresh, handOver, loadSave, writeSave, type Save } from './save';
import { trial } from './trial';
import { statsFor, type Stats } from './upgrades';
import { Hud } from './hud';
import { CAN_FILL, clockText, fullScreen, pauseScreen, resultsScreen, startScreen, type Screen } from './screens';
import { Radio } from './radio';
import { fetchTale, tale } from './tale';
import { CALLS, EPILOGUE, PROLOGUE, VISIT, type Call, type NoteId } from './story';
import { workbench } from './shop';
import { Touch } from './touch';
import { label, loadFonts, makeFonts } from './text';
import { gearCard, noteCard } from './cards';
import { BOMBS, SCATTER, type Gear } from './weapons';

export interface Shot {
  x: number; y: number; w: number; h: number; vx: number; vy: number; g: number;
  friendly: boolean; damage: number; life: number; kind: 'bullet' | 'junk' | 'wave' | 'canister' | 'breach' | 'spore' | 'pellet' | 'bottle' | 'glass';
  /** Who fired it, and whether it now chases them. */
  owner?: Enemy; homing?: boolean;
  /** Set for shots that go through people: everyone hit so far. */
  struck?: Set<Enemy>;
  /** Height of the part that hits, measured from its top, when that is more than what is drawn. */
  tall?: number;
  /** For what the hero fires: the end of the barrel. It starts further back, to hit an enemy the hero stands in. From here on it is drawn, and hits the scenery. */
  muzzle?: number;
  /** Canisters: ms left before it goes off, once it has landed, and what it lies on. */
  fuse?: number; on?: Ledge | null;
}
const FUSE = 650, BLAST = 45; // ms, px
const WRECK = 2.28; // how far in front a fallen boss lies: behind everyone who walks past
const inBarrel = (p: Shot) => p.muzzle !== undefined && (p.muzzle - p.x) * p.vx > 0;
interface Foe { id: string; kind: Kind; x: number; y: number; from: number; to: number } // px
interface LiveFight { id: string; area: string; boss: boolean; room: Rect; gates: Box[]; waves: Foe[][]; state: 'waiting' | 'on' | 'done'; wave: number; foes: Enemy[]; rest: number }
interface Corpse { img: Phaser.GameObjects.Image; x: number; y: number; vy: number; facing: number; t: number; ms: number; look: (k: number) => Pose; stays: boolean; lies: number }
/** Explosions and the like: a picture that plays once. Its ms, and the sheet if it is not `fx`. */
const BOOMS = { boom: [420, 'fx'], powder: [260, 'fx'], burst: [220, 'chandelier-drop'] } as const;
interface Boom { x: number; y: number; t: number; tag: keyof typeof BOOMS; facing: number; img: Phaser.GameObjects.Image }
/** Somebody who only passes through, and is gone once `update` says no. */
export interface Passer { update(dt: number): boolean; draw(): void; destroy(): void }
interface Spark { x: number; y: number; vx: number; vy: number; life: number; color: number; size: number }
/** A piece of scrap flying out of something and then into the hero's pocket. */
interface Bit { x: number; y: number; vx: number; vy: number; t: number; amount: number; img: Phaser.GameObjects.Image }

const FOES = gather(a => a.spawns, ([kind, x, y, from, to], a, id): Foe => ({ id: `foe:${id}`, kind, x: (x + a.x) * TILE, y: y * TILE, from: (from + a.x) * TILE, to: (to + a.x) * TILE }));
const OMENS = gather(a => a.omen && [a.omen], (o, a, id) => ({ id: `omen:${id}`, rect: px(shift(o.at, a)), feet: o.floor * TILE, depth: -2.02 + o.behind * 0.05 }));
const VOICES = gather(a => a.calls, ([id, at], a) => ({ id, rect: px(shift(at, a)) }));
const NOTES = gather(a => a.notes, ([id, x, y, how], a) => ({ id, x: (x + a.x) * TILE, y: y * TILE, wall: how === 'wall' }));
const SECRETS = gather(a => a.secrets, (b, a, id) => ({ id, rect: px(shift(b, a)) }));

export class GameScene extends Phaser.Scene {
  player!: Player;
  world!: World;
  /** Only trying out a boss: see trial.ts. */
  private readonly start = trial();
  save: Save = this.start ?? loadSave() ?? fresh();
  stats: Stats = statsFor(this.save.upgrades);
  enemies: Enemy[] = [];
  shots: Shot[] = [];
  /** Whichever boss is awake. */
  boss?: Titan;
  private tries = 0; // how often it has beaten the hero, up to 2
  won = false;
  /** A menu that is open. The game stands still behind it. */
  screen: Screen | null = null;
  private maker: (s: GameScene) => Screen = pauseScreen; // what it was made with
  private thumbs = false;     // made for thumbs
  /** The workbench within reach, in px. */
  bench: { x: number; y: number } | null = null;
  /** The note within reach, and the floor there. */
  note: { id: NoteId; x: number; y: number } | null = null;
  rng: () => number = Math.random;
  /** Ids of everything broken, taken or paid for, ever. */
  private taken = new Set<string>();
  /** For pictures of the level: hides the hero and the HUD. */
  photo = false;
  /** Enemies and fights beaten before the last rest at a camp. They stay beaten. */
  private cleared = new Set<string>();
  private beaten = new Set<string>(); // since then
  private fights: LiveFight[] = [];
  private scenery!: Scenery;
  private fixtures?: Fixtures;
  hazards!: Hazards;
  private fires: Campfire[] = [];
  private hints: { label: Phaser.GameObjects.BitmapText; keys: string; pad: string; touch: string }[] = [];
  private hud!: Hud;
  private radio!: Radio;
  private papers: { id: NoteId; img: Phaser.GameObjects.Image; glint: Phaser.GameObjects.Image; wall: boolean }[] = [];
  private touch?: Touch;
  private width = VIEW.w; // the picture's, when it was last looked at
  private lag = 0; // ms of real time not simulated yet
  private drawn = 0; // game time when the last picture was drawn
  private sparks: Spark[] = [];
  private corpses: Corpse[] = [];
  passers: Passer[] = [];
  private bits: Bit[] = [];
  private booms: Boom[] = [];
  /** The boss, walking by far away. */
  private omen: { img: Phaser.GameObjects.Image; feet: number; t: number; steps: number } | null = null;
  private shotSprites = new Map<Shot, Phaser.GameObjects.Image>();
  private frozen = 0;
  private deadFor = -1;
  private wonFor = 0;
  private born = 0; // ms since the hero stood up
  private unsaved = 0;
  private stale = false;   // another tab has saved since: this one must not overwrite that
  private missing = false; // a file did not arrive
  private left = false;    // another window is in front
  private area = '';
  private shaking = { amount: 0, left: 0, total: 1 };
  private cam = { x: 0, y: 0 };
  private g!: Phaser.GameObjects.Graphics;
  private readonly score = new Score();

  constructor() { super('game'); }

  preload() {
    const bar = this.add.graphics(), x = VIEW.w / 2 - 60, y = VIEW.h / 2 - 2;
    this.load.on('progress', (done: number) => bar.clear().fillStyle(0x2a3137).fillRect(x, y, 120, 4).fillStyle(0xc3cdc9).fillRect(x, y, Math.round(120 * done), 4));
    this.load.once('complete', () => { this.load.off('progress'); bar.destroy(); }); // more is loaded later, without a bar
    this.load.on('loaderror', () => { this.missing = true; });
    loadArt(this); loadScenery(this); loadFonts(this);
    if (this.isNew) fetchTale(this, PROLOGUE);
  }

  create() {
    // A file is missing: get the whole page once more. If that does not help and the game cannot do without it, say so.
    const [visit] = performance.getEntriesByType('navigation') as PerformanceNavigationTiming[];
    if (this.missing && visit?.type !== 'reload') { this.scene.pause(); location.reload(); return; }
    try { this.build(); } catch (e) {
      this.scene.pause();
      document.getElementById('game')!.innerHTML = '<p>The game could not be loaded.<br>Please reload the page to try again.</p>';
      throw e;
    }
  }

  private build() {
    makeFonts(this);
    this.scenery = new Scenery(this, new World().grid);
    this.fires = CAMPS.slice(1).map(c => new Campfire(this, c.x * TILE, c.y * TILE)); // the first is only where the story starts
    this.hints = gather(a => a.hints, ([x, y, keys, pad = keys, touch = keys], a) => ({ label: label(this, (x + a.x) * TILE, y * TILE, keys).setOrigin(0.5, 0).setDepth(4), keys, pad, touch }));
    this.g = this.add.graphics().setDepth(2.65); // sparks and health bars, over the characters
    this.papers = NOTES.map(({ id, x, y, wall }) => ({
      id, wall, img: addProp(this, wall ? 'note-wall' : 'note', x, wall ? y : y + 1).setOrigin(0.5, wall ? 0.5 : 1).setDepth(1.53), glint: addProp(this, 'glint0', x + 4, wall ? y - 5 : y - 12).setDepth(1.56),
    }));
    this.hud = new Hud(this);
    this.radio = new Radio(this);
    this.touch = new Touch(this);
    const given = handOver(this.save);
    this.begin();
    if (given) this.hud.title('Welcome back', `You now have a pipe hammer and a shotgun. ${controls.say('Q changes', 'The left bumper changes', 'The small button beside Attack changes')} weapons.`);
    else if (this.practice) this.hud.title('Practice', 'Right before a boss. Nothing is saved.');
    else if (this.save.ms > 5000) this.hud.title('Welcome back', `${clockText(this.save.ms)} played.${controls.say(' Esc opens the menu.', ' Start opens the menu.', '')}`);
    if (POCKET || this.isNew) { this.born = 1000; this.follow(0); this.show(startScreen); } // with the level behind it, not a black screen

    const on = (key: string, act: () => void) => this.input.keyboard!.on(`keydown-${key}`, (e: KeyboardEvent) => { if (!e.repeat && !e.ctrlKey && !e.metaKey && !e.altKey) act(); });
    on('M', () => { toggleMute(); this.say(this.player.cx, this.player.cy - 48, isMuted() ? 'SOUND OFF' : 'SOUND ON'); });
    on('F', fullScreen);
    if (import.meta.env.DEV) on('T', toggleTuningPanel); // not on the website

    addEventListener('pagehide', () => { if (this.unsaved) this.store(); });
    addEventListener('storage', e => { if (e.key === SAVE_KEY || e.key === null) this.stale = true; });
    const back = () => { if (this.stale && document.visibilityState === 'visible') location.reload(); }; // with the newer save
    addEventListener('focus', back);
    document.addEventListener('visibilitychange', back);
    // Nobody is playing while another window or app is in front.
    const pause = () => { if (this.playing) this.show(pauseScreen); };
    addEventListener('blur', () => setTimeout(() => { if (!document.hasFocus()) { this.left = true; pause(); } }, 100));
    for (const sign of ['focus', 'pointerdown', 'keydown']) addEventListener(sign, () => { this.left = false; }, true);
    document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'visible') return; pause(); if (this.unsaved) this.store(); }); // phones may never come back
    if (!POCKET) return;
    // Nor while a phone is held upright, or right after its full screen has ended.
    UPRIGHT.addEventListener('change', () => { if (UPRIGHT.matches) pause(); });
    document.addEventListener('fullscreenchange', () => { if (!document.fullscreenElement) pause(); });
    const turn = document.querySelector<HTMLButtonElement>('#turn button')!;
    turn.hidden = !CAN_FILL; turn.onclick = fullScreen; // which turns the picture by itself
  }
  /** Nobody has played this save yet. */
  get isNew() { return !this.save.ms; }
  get practice() { return !!this.start; }
  prologue() { this.show(tale(PROLOGUE, 'tale', s => s.close())); }
  private get playing() { return !this.screen && this.deadFor < 0 && !this.won; }
  /** The hero is down, and will wake up at the last camp. */
  get fallen() { return this.deadFor >= 0 && !this.won; }
  /** Whether the fire at a camp has been lit. The first camp has none. */
  burns(i: number) { return i > 0 && (i <= this.campIndex || this.save.camps.includes(CAMPS[i].id)); }
  /** Nobody is looking: another window is in front, or the phone is held upright. */
  get away() { return this.left || (POCKET && UPRIGHT.matches); }

  /** Open a menu, or close it. */
  show(make: (s: GameScene) => Screen) { this.close(); this.maker = make; this.thumbs = controls.by === 'touch'; this.screen = make(this); }
  close() { this.screen?.destroy(); this.screen = null; controls.clear(); }

  /** The screen has changed: a phone was turned, or full screen came or went. */
  refit() {
    this.touch?.settle();
    if (!this.player || this.width === VIEW.w) return;
    this.width = VIEW.w;
    this.cam = this.cameraTarget();
    this.follow(0);
    if (this.screen) this.show(this.maker);
  }

  buy(id: string, cost: number) {
    this.save.scrap -= cost;
    this.save.upgrades[id] = (this.save.upgrades[id] ?? 0) + 1;
    this.stats = statsFor(this.save.upgrades);
    this.player.refill();
    this.store();
  }

  /** Back to the last camp, keeping everything found since. */
  retry() {
    for (const b of this.bits) this.gain(b.amount); // still in the air
    this.save.taken = [...this.taken];
    this.begin();
    this.store();
  }
  /** Forget everything and start from the beginning. */
  restart() { this.save = fresh(); this.begin(); this.store(); this.prologue(); }

  /** Put the hero at the last camp, with everything since then back in place. */
  begin(save = this.save) {
    this.save = save;
    this.taken = new Set(save.taken);
    this.cleared = new Set(save.cleared);
    this.beaten.clear();
    this.stats = statsFor(save.upgrades);
    this.player?.destroy();
    for (const e of this.enemies) e.destroy();
    for (const o of [...this.corpses, ...this.bits, ...this.booms, ...this.shotSprites.values()]) ('img' in o ? o.img : o).destroy();
    for (const o of this.passers) o.destroy();
    this.fixtures?.destroy();
    this.hazards?.destroy(); this.hazards = new Hazards(this);
    this.omen?.img.destroy(); this.omen = null;
    this.enemies = []; this.shots = []; this.sparks = []; this.corpses = []; this.bits = []; this.booms = []; this.passers = [];
    this.shotSprites.clear();
    this.boss = undefined;
    this.won = false;
    this.frozen = this.lag = this.drawn = this.wonFor = this.born = 0; this.deadFor = -1;
    this.bench = this.note = null;
    this.radio.stop();
    this.shaking = { amount: 0, left: 0, total: 1 };
    controls.clear();

    this.world = new World(this.taken);
    this.scenery.use(this.world.grid);
    for (const c of this.world.cracked) this.scenery.refresh(c.box);
    this.fixtures = new Fixtures(this, this.world);
    const start = CAMPS[this.campIndex];
    this.player = new Player(this, start.x * TILE, start.y * TILE);
    for (const f of FOES) if (!this.cleared.has(f.id)) this.addFoe(f);
    this.fights = gather(a => a.fights, (f, a, id): LiveFight => {
      const last = f.waves.length - 1, boss = !!f.boss, won = this.cleared.has(`fight:${id}`), slain = this.taken.has(`boss:${a.id}`);
      return {
        id: `fight:${id}`, area: a.id, boss, room: px(shift(f.room, a)), gates: f.gates.map(g => shift(g, a)), foes: [], rest: 0,
        // Whoever won this fight before there was a boss in it only has the boss left. So has whoever has met it.
        state: won && (!boss || slain) ? 'done' : 'waiting', wave: boss && (won || this.taken.has(`met:${a.id}`)) ? last - 1 : -1,
        waves: f.waves.map((w, i) => w.map(([kind, x, y, from, to], j) => ({ id: boss && i === last ? `boss:${a.id}` : `foe:${id}:${i}.${j}`, kind, x: (x + a.x) * TILE, y: y * TILE, from: (from + a.x) * TILE, to: (to + a.x) * TILE }))),
      };
    });
    for (const f of this.fights) if (f.boss) {
      const [{ id, kind, x, y }] = f.waves[f.waves.length - 1], slain = this.taken.has(id);
      this.scenery.mask(f.area, !slain);
      if (slain) this.corpses.push({ img: addSprite(this, kind, ['wreck', 0], WRECK), x, y, vy: 0, facing: 1, t: 1, ms: 1, look: () => ['wreck', 0], stays: true, lies: 0 });
    }
    this.cam = this.cameraTarget();
    this.area = '';
  }

  // --- world -----------------------------------------------------------------
  get clock() { return this.world.clock; }
  get campIndex() { return Math.max(0, CAMPS.findIndex(c => c.id === this.save.camp)); }
  /** Whether the gates of a fight are down. */
  get locked() { return this.fights.some(f => f.state === 'on'); }
  /** Whoever is left to beat before the gates open. */
  get rivals() { return this.fights.find(f => f.state === 'on')?.foes.filter(e => !e.dead) ?? []; }
  solidAt(x: number, y: number) { return this.world.grid.solid(x, y); }
  /** Whether nothing solid is between two points. */
  clear(x0: number, y0: number, x1: number, y1: number) {
    const n = Math.ceil(Math.hypot(x1 - x0, y1 - y0) / 14);
    for (let i = 1; i < n; i++) if (this.solidAt(x0 + (x1 - x0) * i / n, y0 + (y1 - y0) * i / n)) return false;
    return true;
  }
  /** Something to stand on that stays put. */
  firmAt(x: number, y: number) { return this.solidAt(x, y) || this.world.ledges.some(l => l.still && l.on && x >= l.x && x < l.x + l.w && y >= l.y && y < l.y + 12); }
  private addFoe(f: Foe) {
    const e = spawn(f.kind, this, f.x, f.y, f.from, f.to);
    e.id = f.id;
    this.enemies.push(e);
    return e;
  }
  /** Remember that something is gone for good. True the first time. */
  private take(id: string) {
    if (this.taken.has(id)) return false;
    this.taken.add(id);
    this.unsaved ||= 1;
    return true;
  }
  /** Whether a weapon has been found. */
  owns(id: Gear) { return this.taken.has(`gear:${id}`); }
  private store() {
    if (this.stale) return;
    this.save.taken = [...this.taken];
    this.unsaved = 0;
    // Scrap in the air counts already, in case the page is closed before it lands.
    writeSave({ ...this.save, scrap: this.bits.reduce((n, b) => n + b.amount, this.save.scrap) });
  }

  // --- effects ---------------------------------------------------------------
  freeze(ms: number) { this.frozen = Math.max(this.frozen, ms * T.hitstop); }
  shake(amount: number, ms: number) {
    if (this.shaking.left > 0 && this.shaking.amount > amount) return;
    this.shaking = { amount, left: ms, total: ms };
  }
  burst(x: number, y: number, n: number, color: number, speed: number, dir = 0) {
    for (let i = 0; i < n; i++) {
      const a = Math.random() * Math.PI * 2, s = speed * (0.4 + Math.random() * 0.6);
      this.sparks.push({ x, y, vx: Math.cos(a) * s + dir * speed * 0.6, vy: Math.sin(a) * s - speed * 0.3, life: 200 + Math.random() * 250, color, size: 2 + Math.floor(Math.random() * 3) });
    }
  }
  say(x: number, y: number, text: string) {
    const t = label(this, x, y, text).setOrigin(0.5).setDepth(5);
    this.tweens.add({ targets: t, y: y - 14, alpha: 0, duration: 700, onComplete: () => t.destroy() });
  }
  fire(s: Shot) { this.shots.push(s); }

  /** Throw out scrap. It flies to the hero by itself, so none is ever lost. */
  spill(x: number, y: number, amount: number) {
    const n = Math.min(amount, 9);
    for (let i = 0; i < n; i++) this.bits.push({
      x, y, vx: (Math.random() * 2 - 1) * 130, vy: -120 - Math.random() * 150, t: -Math.random() * 160,
      amount: Math.floor(amount / n) + (i < amount % n ? 1 : 0), img: addProp(this, `bit${i % 3}`, x, y).setDepth(2.62),
    });
  }
  private gain(amount: number) { this.save.scrap += amount; this.hud.gained(amount); this.unsaved ||= 1; }

  // --- what happens to things --------------------------------------------------
  /** Only the picture of an explosion. */
  boom(x: number, y: number, tag: Boom['tag'], facing = 1) { this.booms.push({ x, y, t: 0, tag, facing, img: addSprite(this, BOOMS[tag][1], [tag, 0], 2.64) }); }
  /** An explosion. Everyone near feels it, except the hero when it is their own doing. */
  blast(x: number, y: number, own: boolean) {
    const near = (r: Rect) => Math.hypot(Math.max(r.x - x, 0, x - r.x - r.w), Math.max(r.y - y, 0, y - r.y - r.h)) < BLAST;
    this.boom(x, y, 'boom');
    this.burst(x, y, 12, 0x6b7778, 230);
    this.shake(4, 180);
    sfx('boom', x);
    for (const e of [...this.enemies]) if (!e.dead && near(e.rect)) { e.pierce(own ? 6 : 4, Math.sign(e.cx - x) || 1, 130); if (own && !e.dead) e.jolt(); }
    const r = { x: x - BLAST, y: y - BLAST, w: 2 * BLAST, h: 2 * BLAST };
    this.strike(r, 1, CRACKED_HITS); this.hazards.clearAir(r);
    if (own) this.freeze(60); else if (near(this.player.rect)) this.player.hurt(1, x);
  }

  /** The blade, a bullet or an explosion hits the scenery. */
  strike(r: Rect, dir: number, force = 1) {
    let any = false;
    for (const c of this.world.crates) if (!c.broken && hits(r, { x: c.x - 15, y: c.y - 30, w: 30, h: 30 })) {
      c.broken = any = true;
      this.burst(c.x, c.y - 14, 12, 0x90795a, 190, dir);
      if (this.take(c.id)) this.spill(c.x, c.y - 16, c.scrap);
      sfx('crate', c.x);
    }
    for (const c of this.world.cracked) if (c.hits < CRACKED_HITS && hits(r, { x: c.rect.x - 4, y: c.rect.y, w: c.rect.w + 8, h: c.rect.h })) {
      any = true;
      this.shake(3, 120);
      const face = { x: clamp(r.x + r.w / 2, c.rect.x, c.rect.x + c.rect.w), y: clamp(r.y + r.h / 2, c.rect.y, c.rect.y + c.rect.h) };
      if ((c.hits += force) < CRACKED_HITS) { this.burst(face.x, face.y, 8, 0x6b7778, 150, -dir); sfx('stone', face.x); continue; }
      this.world.grid.fill(c.box, false);
      this.scenery.refresh(c.box);
      for (let i = 0; i < 5; i++) this.burst(c.rect.x + Math.random() * c.rect.w, c.rect.y + Math.random() * c.rect.h, 7, i % 2 ? 0x4f5b60 : 0x6b7778, 210, dir);
      this.take(c.id);
      sfx('collapse', face.x);
    }
    return any;
  }

  /** Plays the death animation where the enemy fell, then fades it out unless something remains of it, and pays for it once. */
  foeDied(e: Enemy, img: Phaser.GameObjects.Image, ms: number) {
    if (e.remains) img.setDepth(WRECK);
    this.corpses.push({ img, x: e.cx, y: e.feet, vy: 0, facing: e.facing, t: 0, ms, look: k => e.corpse(k), stays: e.remains, lies: e.lies });
    if (!e.id) return; // one that another has let out
    this.beaten.add(e.id);
    if (this.take(e.id)) this.spill(e.cx, e.cy, e.worth);
  }
  playerDied() { this.deadFor = 0; this.bench = this.note = null; this.save.deaths++; this.unsaved ||= 1; }
  bossDied(who: Titan) {
    const fight = this.fights.find(f => f.foes.includes(who));
    if (fight) { // one of those on the way: it stays beaten, even if the hero never gets to the next camp
      this.boss = undefined;
      if (who.calls[1]) this.call(who.calls[1]);
      this.cleared.add(fight.id);
      this.save.cleared = [...this.cleared];
      this.store();
      return;
    }
    this.won = true;
    this.shots = [];
    for (const e of [...this.enemies]) if (!e.dead) e.pierce(99, 1, 0); // its magpies fall with it
    this.store();
  }

  private rest(i: number) {
    const c = CAMPS[i], isNew = this.save.camp !== c.id, p = this.player;
    // Resting where they rested before only keeps the fights they won. Whoever else they beat is back after a death.
    const kept = [...this.beaten].filter(id => isNew || id.startsWith('fight:'));
    if (!isNew && !p.worn && !kept.length) return;
    const quiet = !isNew && p.hp === this.stats.maxHp && p.kits === this.stats.kits; // only short of shells
    p.refill();
    if (isNew || kept.length) {
      this.save.camp = c.id;
      if (!this.save.camps.includes(c.id)) this.save.camps.push(c.id);
      for (const id of kept) { this.cleared.add(id); this.beaten.delete(id); }
      this.save.cleared = [...this.cleared];
      this.store();
    }
    if (quiet) return;
    this.say(c.x * TILE, c.y * TILE - 98, isNew ? 'Camp reached' : 'Rested');
    sfx(isNew ? 'camp' : 'rested');
  }

  // --- loop ------------------------------------------------------------------
  update(_time: number, delta: number) {
    if (!this.player) return; // a file is missing, and the page is about to load again
    controls.poll();
    // On a 60 Hz screen, frame times wobble around 16.7 ms: treat those as exactly one step, so motion stays even.
    // After a long stall the game slows down rather than jumping ahead.
    this.lag = Math.abs(delta - STEP) < 2 ? STEP : Math.min(this.lag + delta, 3 * STEP);
    for (; this.lag > STEP - 0.01; this.lag -= STEP) if (!this.screen) this.tick();
    if (this.screen && this.thumbs !== (controls.by === 'touch')) this.show(this.maker); // thumbs need bigger buttons than a mouse
    if (this.screen) this.screen.update(delta);
    else if (controls.menu.includes('pause') && this.playing) { sfx('ok'); this.show(pauseScreen); }
    else controls.menu.length = 0;
    if (this.unsaved && (this.unsaved += delta) > 1500) this.store();
    this.draw(delta);
    this.score.update(this, delta);
  }

  private tick() {
    if (this.frozen > 0) this.frozen -= STEP; else this.step(STEP);
    this.shaking.left -= STEP;
    this.follow(STEP);
  }

  private step(dt: number) {
    controls.tick(dt);
    this.born += dt;
    if (!this.won) this.save.ms += dt; else if ((this.wonFor += dt) > 2600) { this.show(tale(this.found.notes < NOTES.length ? EPILOGUE : [...EPILOGUE, VISIT], 'end', s => s.show(resultsScreen))); return; }
    if (this.deadFor >= 0 && !this.won && (this.deadFor += dt) > 1300) { this.retry(); return; } // a win still counts when both fall
    const { world, player: p } = this;
    world.step(dt, p.body);
    p.body.step(world.grid, world.ledges, dt);
    // Enemies far from the hero sleep.
    const awake = this.enemies.filter(e => Math.abs(e.cx - p.cx) < 760 && Math.abs(e.cy - p.cy) < 560);
    for (const e of awake) e.body.step(world.grid, world.ledges, dt);
    p.update(dt);
    for (const e of awake) if (!e.dead) e.update(dt);
    const jet = world.burns(p.rect);
    if (jet) p.hurt(1, jet.x + jet.w / 2);
    for (const e of awake) if (!e.dead) { const j = world.burns(e.rect); if (j) e.touchJet(j.x + j.w / 2); }
    this.runFights(dt);
    this.enemies = this.enemies.filter(e => !e.dead);
    this.moveShots(dt / 1000);
    this.hazards.step(dt);
    this.moveLoose(dt);
    this.passers = this.passers.filter(o => o.update(dt) || o.destroy());
    this.moveOmen(dt);
    if (p.state !== 'dead') this.look();
  }

  /** Whatever the hero walks into: camps, scrap, secrets, new areas and the boss. */
  private look() {
    const { player: p, world } = this, r = p.rect;
    for (const l of world.loot) if (!l.taken && hits(r, { x: l.x - 12, y: l.y - 26, w: 24, h: 26 })) {
      l.taken = true;
      this.burst(l.x, l.y - 10, 8, 0xffe3a0, 120);
      if (this.take(l.id)) this.gain(l.amount);
      sfx(l.amount >= 5 ? 'hoard' : 'scrap', l.x);
    }
    for (const f of world.gear) if (!f.taken && hits(r, { x: f.x - 14, y: f.y - 40, w: 28, h: 40 })) {
      f.taken = true;
      this.take(`gear:${f.id}`);
      p.found(f.id);
      this.burst(f.x, f.y - 16, 14, 0xffe3a0, 150);
      sfx('found');
      this.show(s => gearCard(s, f.id));
      return;
    }
    for (const s of SECRETS) if (!this.save.secrets.includes(s.id) && hits(r, s.rect)) {
      this.save.secrets.push(s.id);
      this.unsaved ||= 1;
      this.hud.title('SECRET FOUND', `${this.save.secrets.length} of ${SECRETS.length}`);
      sfx('secret');
    }
    for (const o of OMENS) if (hits(r, o.rect) && this.take(o.id)) this.omen = { img: addSprite(this, 'boss', ['charge', 0], o.depth).setTint(0x2b363d).setTintMode(Phaser.TintModes.FILL).setAlpha(0.7), feet: o.feet, t: -500, steps: 0 };
    // Jumping over the fire counts as reaching it, too, however high.
    const near = CAMPS.findIndex((c, i) => i > 0 && p.cx > c.x * TILE - 40 && p.cx < c.x * TILE + 92 && p.body.feet > c.y * TILE - 320 && p.body.feet < c.y * TILE + 16 && this.clear(p.cx, p.cy, p.cx, c.y * TILE - 8));
    this.bench = near > 0 && p.grounded && p.body.feet > CAMPS[near].y * TILE - 16 ? { x: CAMPS[near].x * TILE + 52, y: CAMPS[near].y * TILE } : null;
    if (near > 0) {
      this.rest(near);
      if (this.bench && controls.take('use', 200)) { this.show(workbench); return; }
    }
    const note = p.grounded && !this.bench ? NOTES.find(n => Math.abs(n.x - p.cx) < 26 && n.y > p.body.y - 20 && n.y < p.body.feet + 8) : undefined;
    this.note = note ? { id: note.id, x: note.x, y: p.body.feet } : null;
    if (note && controls.take('use', 200)) { this.take(`note:${note.id}`); this.show(noteCard([note.id])); return; }
    for (const c of VOICES) if (hits(r, c.rect) && (c.id !== 'late' || this.omen)) this.call(c.id); // `late` is about the machine walking by
    const area = areaAt(p.cx / TILE);
    if (area.id !== this.area) {
      const first = !this.area;
      this.area = area.id;
      if (!first || this.save.ms < 3000) this.hud.title(area.title);
    }
    if (!this.boss && !this.won && p.cx / TILE > ARENA.left + 1.2) {
      world.grid.fill(ARENA.door); world.grid.fill(ARENA.lid);
      this.fixtures!.shut([ARENA.door]);
      this.boss = new Boss(this, ARENA.start * TILE, ARENA.floor * TILE, ARENA.left * TILE, ARENA.right * TILE);
      this.enemies.push(this.boss);
      this.greet(this.boss);
      if (fetchTale(this, [...EPILOGUE, VISIT])) this.load.start(); // to have them ready when it falls
      this.shake(5, 300);
      sfx('shutter', ARENA.door[0] * TILE);
    }
  }

  /** The radio speaks up, once. If the hero falls before it has finished, it says so again. */
  call(id: Call) { if (!this.taken.has(`radio:${id}`)) this.radio.say(id, CALLS[id], () => this.take(`radio:${id}`)); }

  private runFights(dt: number) {
    for (const f of this.fights) {
      if (f.state === 'waiting' && hits(this.player.rect, f.room) && this.player.state !== 'dead') {
        f.state = 'on'; f.rest = 500;
        for (const g of f.gates) this.world.grid.fill(g);
        this.fixtures!.shut(f.gates);
        this.shake(4, 220);
        for (const g of f.gates) sfx('shutter', g[0] * TILE);
        sfx('drums');
      }
      if (f.state !== 'on' || f.foes.some(e => !e.dead)) continue;
      if ((f.rest -= dt) > 0) continue;
      f.wave++; f.rest = 700;
      if (f.boss && f.wave === f.waves.length - 1) { this.wake(f); continue; }
      if (f.wave < f.waves.length) {
        f.foes = f.waves[f.wave].map(foe => { const e = this.addFoe(foe); e.arrive(); this.burst(e.cx, e.cy, 16, 0x6b7778, 170); return e; });
        if (f.wave) sfx('drums', undefined, 0.6);
        continue;
      }
      f.state = 'done';
      this.beaten.add(f.id);
      if (this.take(f.id)) this.spill(this.player.cx, this.player.cy - 60, 10);
      for (const g of f.gates) this.world.grid.fill(g, false);
      this.fixtures!.open();
      for (const g of f.gates) sfx('chain', g[0] * TILE);
      sfx('victory');
    }
  }

  /** What Ada has to say about a boss. */
  greet(who: Titan) {
    this.call(who.calls[0]);
    if (who.calls[2] && this.tries > 1) this.call(who.calls[2]);
  }

  /** The last wave of some fights was part of the room all along. */
  private wake(f: LiveFight) {
    this.tries = this.take(`met:${f.area}`) ? 0 : this.take(`again:${f.area}`) ? 1 : 2;
    this.scenery.mask(f.area, false);
    this.world.unmask(f.area);
    this.boss = this.addFoe(f.waves[f.wave][0]) as Titan;
    f.foes = [this.boss];
    if (!this.boss.later) this.greet(this.boss);
    this.shake(5, 300);
    sfx('drums', undefined, 0.8);
  }

  private moveShots(s: number) {
    for (const p of this.shots) {
      p.life -= s * 1000;
      if (p.kind === 'canister') { this.moveCanister(p, s); continue; }
      if (p.kind === 'bottle') { this.moveBottle(p, s); continue; }
      if (p.homing && p.owner && !p.owner.dead) {
        const dx = p.owner.cx - p.x, dy = p.owner.cy - p.y, d = Math.hypot(dx, dy) || 1;
        p.vx = dx / d * 620; p.vy = dy / d * 620;
      }
      p.vy += p.g * s; p.x += p.vx * s; p.y += p.vy * s;
      const r = { x: p.x - p.w / 2, y: p.y - p.h / 2, w: p.w, h: p.tall ?? p.h };
      if (p.struck) { // goes through everything but walls
        this.strike(r, Math.sign(p.vx), CRACKED_HITS);
        for (const e of [...this.enemies]) if (!e.dead && !p.struck.has(e) && hits(r, e.rect)) { p.struck.add(e); e.pierce(p.damage, Math.sign(p.vx), 200); this.freeze(45); }
        if (this.solidAt(p.x, p.y)) { p.life = 0; this.burst(p.x, p.y, 12, 0xc8f0dc, 200); }
        continue;
      }
      const inside = inBarrel(p);
      if (p.friendly && !inside && this.strike(r, Math.sign(p.vx))) { p.life = 0; continue; }
      if (p.kind === 'spore' && !p.friendly && this.sow(p, r, s)) { p.life = 0; continue; }
      if (p.kind === 'glass' && !p.friendly && this.smash(p, r)) continue;
      if (!inside && this.solidAt(p.x, p.y)) { p.life = 0; this.burst(p.x, p.y, 4, 0x9aa0a6, 90); continue; }
      if (p.friendly) {
        const e = this.enemies.find(e => !e.dead && hits(r, e.rect));
        if (e) { p.life = 0; e.takeHit(p.damage, Math.sign(p.vx), p.kind === 'pellet' ? SCATTER.knock : 60, false); this.freeze(25); }
      } else if (hits(r, this.player.rect) && this.player.hurt(p.damage, p.x) && p.kind !== 'wave') p.life = 0;
    }
    this.shots = this.shots.filter(p => p.life > 0);
  }

  /** A crystal breaks on whatever it meets. A shot breaks it in the air. True when it is gone. */
  private smash(p: Shot, r: Rect) {
    const mine = this.shots.find(o => o.friendly && o.life > 0 && o.kind !== 'bottle' && Math.abs(o.x - p.x) < 15 && Math.abs(o.y - p.y) < 20), down = this.solidAt(p.x, p.y + 6);
    if (!mine && !down && !this.solidAt(p.x, p.y) && !(hits(r, this.player.rect) && this.player.hurt(p.damage, p.x))) return false;
    p.life = 0;
    if (mine && !mine.struck) mine.life = 0;
    this.boom(p.x, down ? Math.floor((p.y + 6) / TILE) * TILE : p.y, 'burst', p.vx < 0 ? -1 : 1);
    sfx('crystal', p.x);
    return true;
  }

  /** A spore bursts into a cloud on whatever it meets. A shot pops it in the air. True when it is gone. */
  private sow(p: Shot, r: Rect, s: number) {
    const mine = this.shots.find(o => o.friendly && o.life > 0 && o.kind !== 'bottle' && o.kind !== 'canister' && Math.abs(o.x - p.x) < 15 && Math.abs(o.y - p.y) < 20);
    if (mine) { if (!mine.struck) mine.life = 0; this.burst(p.x, p.y, 10, 0xa7ad5a, 150); sfx('puff', p.x); return true; }
    const landed = p.vy > 0 && this.world.ledges.some(l => l.on && p.x > l.x && p.x < l.x + l.w && p.y + 6 >= l.y && p.y + 6 - p.vy * s <= l.y + 1);
    if (!landed && !this.solidAt(p.x, p.y + 5) && !this.solidAt(p.x, p.y) && !(hits(r, this.player.rect) && this.player.hurt(p.damage, p.x))) return false;
    this.burst(p.x, p.y, 6, 0xa7ad5a, 120);
    this.hazards.cloud(p.x - Math.sign(p.vx) * 6, p.y - (p.vy > 0 ? 16 : 0), 1450);
    return true;
  }

  /** A magpie's load: falls, lies there for a moment, goes off. Knocked away by the blade it goes off on whatever it meets. */
  private moveCanister(p: Shot, s: number) {
    const { ledges } = this.world, r = { x: p.x - 9, y: p.y - 9, w: 18, h: 18 };
    const go = (own: boolean) => { p.life = 0; this.blast(p.x, p.y, own); };
    if (p.friendly) {
      p.x += p.vx * s; p.y += p.vy * s;
      if (p.life <= 0 || this.solidAt(p.x, p.y) || this.enemies.some(e => !e.dead && hits(r, e.rect)) || this.strike(r, Math.sign(p.vx), CRACKED_HITS)) go(true);
      return;
    }
    const mine = this.shots.find(o => o !== p && o.friendly && o.kind !== 'canister' && Math.abs(o.x - p.x) < 14 && Math.abs(o.y - p.y) < 24);
    if (mine) { if (mine.kind !== 'bottle') mine.life = 0; go(true); return; } // shot
    if (p.fuse !== undefined && (p.on ? p.on.on : this.solidAt(p.x, p.y + 9))) { // lying there
      if (p.on) { p.x += p.on.dx; p.y = p.on.y - 7; }
      const before = p.fuse;
      p.fuse -= s * 1000;
      if (Math.floor(before / 130) !== Math.floor(p.fuse / 130)) sfx('beep', p.x);
      if (p.fuse <= 0) go(false);
      return;
    }
    p.vy = Math.min(T.maxFall, p.vy + p.g * s);
    for (let left = p.vy * s; left > 0; left--) {
      p.y += Math.min(1, left);
      const feet = p.y + 7;
      p.on = ledges.find(l => l.on && p.x > l.x && p.x < l.x + l.w && Math.abs(feet - l.y) < 1.2) ?? null;
      if (p.on || this.solidAt(p.x, feet)) { p.vy = 0; p.fuse ??= FUSE; break; }
    }
    if (this.world.water.some(w => p.x > w.x && p.x < w.x + w.w && p.y > w.y + 10)) { p.life = 0; this.burst(p.x, p.y - 6, 12, 0x72c2b0, 170); sfx('splash', p.x); }
  }

  /** A firebomb breaks on whatever it meets, and sets the ground there on fire. Water puts it out. */
  private moveBottle(p: Shot, s: number) {
    const { water, ledges } = this.world, side = Math.sign(p.vx) || 1, base = p.y + 7;
    p.vy = Math.min(T.maxFall, p.vy + p.g * s);
    p.x += p.vx * s; p.y += p.vy * s;
    if (water.some(w => p.x > w.x && p.x < w.x + w.w && p.y > w.y + 10)) { p.life = 0; this.burst(p.x, p.y - 6, 12, 0x72c2b0, 170); sfx('splash', p.x); return; }
    const r = { x: p.x - 8, y: p.y - 8, w: 16, h: 16 }, wall = this.solidAt(p.x + side * 5, p.y);
    const landed = p.vy > 0 && ledges.some(l => l.on && p.x > l.x && p.x < l.x + l.w && base <= l.y + 1 && p.y + 7 >= l.y);
    if (!wall && !landed && p.life > 0 && !this.solidAt(p.x, p.y + 6) && !this.solidAt(p.x, p.y - 6) && !this.enemies.some(e => !e.dead && hits(r, e.rect)) && !this.strike(r, side, CRACKED_HITS)) return;
    p.life = 0;
    const x = wall ? p.x - side * 10 : p.x, { reach } = BOMBS, near = { x: x - reach, y: p.y - reach, w: 2 * reach, h: 2 * reach };
    for (const e of [...this.enemies]) if (!e.dead && hits(near, e.rect)) e.pierce(p.damage, Math.sign(e.cx - x) || side, 110);
    this.strike(near, side, CRACKED_HITS);
    this.hazards.clearAir(near); this.hazards.fire(x, p.y);
    this.shake(3, 140); this.freeze(30);
    sfx('glass', x);
  }

  /** Sparks, falling corpses and flying scrap. */
  private moveLoose(dt: number) {
    const s = dt / 1000, p = this.player;
    for (const k of this.sparks) { k.life -= dt; k.vy += 500 * s; k.x += k.vx * s; k.y += k.vy * s; }
    this.sparks = this.sparks.filter(k => k.life > 0);
    for (const c of this.corpses) {
      c.t += dt;
      if (this.firmAt(c.x, c.y + 1)) c.vy = 0;
      else for (let left = (c.vy = Math.min(T.maxFall, c.vy + T.gravity * s)) * s; left > 0 && !this.firmAt(c.x, c.y + 1); left--) c.y += Math.min(1, left);
      if (c.t > c.ms + 1800 && !c.stays) c.img.destroy();
    }
    this.corpses = this.corpses.filter(c => c.img.active);
    for (const b of this.bits) {
      b.t += dt;
      const dx = p.cx - b.x, dy = p.cy - b.y, d = Math.hypot(dx, dy) || 1;
      if (b.t < 420) { // thrown out, bouncing off the ground
        b.vy += 700 * s;
        if (b.vy > 0 && this.firmAt(b.x, b.y + b.vy * s + 4)) { b.vy *= -0.45; b.vx *= 0.7; }
        if (this.solidAt(b.x + b.vx * s, b.y)) b.vx *= -0.5;
      } else { const pull = Math.min(900, 160 + (b.t - 420) * 1.6); b.vx = dx / d * pull; b.vy = dy / d * pull; }
      b.x += b.vx * s; b.y += b.vy * s;
      if (b.t > 420 && d < 20) { this.gain(b.amount); b.img.destroy(); sfx('scrap', b.x); }
    }
    this.bits = this.bits.filter(b => b.img.active);
    for (const b of this.booms) if ((b.t += dt) > BOOMS[b.tag][0]) b.img.destroy();
    this.booms = this.booms.filter(b => b.img.active);
  }

  /** It crosses the view from right to left, wherever the camera is, and every step shakes the ground. */
  private moveOmen(dt: number) {
    const o = this.omen;
    if (!o) return;
    o.t += dt;
    const far = Math.max(0, o.t) * 0.16, steps = Math.floor(far / 78);
    if (steps > o.steps) { o.steps = steps; this.shake(2.5, 200); sfx('thud', this.cam.x + VIEW.w + 150 - far, 1.3); }
    if (far > VIEW.w + 300) { o.img.destroy(); this.omen = null; return; }
    setPose(o.img, ['charge', (far / 156) % 1], this.cam.x + VIEW.w + 150 - far, o.feet, -1);
  }

  // --- camera ------------------------------------------------------------------
  private cameraTarget() {
    const p = this.player, { w } = VIEW;
    /** Keep the view between two places, or in the middle if it is wider than what lies between them. Never beyond the world. */
    const within = (x: number, from: number, to: number) => clamp(to - from <= w ? (from + to - w) / 2 : clamp(x, from, to - w), 0, WORLD.w * TILE - w);
    if (this.boss instanceof Boss) return { x: within(p.cx - w / 2, (ARENA.left - 1) * TILE, (ARENA.right + 1) * TILE), y: ARENA.floor * TILE - 280 };
    const area = areaAt(p.cx / TILE), fight = this.fights.find(f => f.state === 'on'), room = fight?.room;
    let x = within(p.cx + p.facing * 55 - w / 2, 0, WORLD.w * TILE);
    let y = clamp(p.cy - 210, area.rows[0] * TILE, area.rows[1] * TILE - VIEW.h);
    if (room) {
      x = within(x, room.x, room.x + room.w);
      if (room.h > VIEW.h) y = clamp(y, room.y, room.y + room.h - VIEW.h); else if (fight!.boss) y = room.y + (room.h - VIEW.h) / 2; // all of it, up to the ceiling
    }
    return { x, y };
  }
  private follow(dt: number) {
    const t = this.cameraTarget(), kx = 1 - Math.exp(-dt / 190), ky = 1 - Math.exp(-dt / 130);
    this.cam.x += (t.x - this.cam.x) * kx;
    this.cam.y += (t.y - this.cam.y) * ky;
    const s = this.shaking, power = s.left > 0 ? s.amount * T.shake * s.left / s.total : 0;
    const jitter = () => Math.round((Math.random() * 2 - 1) * power);
    // Rounds the hero's distance to the camera, not the camera itself, or they would tremble by a pixel while both move.
    const { cx, body: { feet } } = this.player, off = (at: number, cam: number) => Math.round(at) - Math.round(at - cam);
    this.cameras.main.setScroll(off(cx, this.cam.x) + jitter(), off(feet, this.cam.y) + jitter());
  }

  // --- drawing ---------------------------------------------------------------
  private drawShot(p: Shot) {
    const loop = (ms: number) => (this.clock / ms) % 1, { kind, friendly } = p;
    // A returned bullet keeps its wide shape; the hero's own shots are 4px tall.
    const [sheet, pose]: [Sheet, Pose] = kind === 'canister' ? ['fx', friendly ? ['canister', loop(260)] : p.fuse === undefined ? ['drop', 0] : ['lit', loop(130)]]
      : kind === 'spore' ? ['spores', ['spore', loop(240)]] : kind === 'bottle' ? ['thrown', ['bottle', loop(240)]] : kind === 'pellet' ? ['thrown', ['pellet', loop(80)]] : kind === 'glass' ? ['chandelier-drop', ['fly', loop(240)]]
      : ['shots', kind === 'junk' && !friendly ? ['junk', loop(240)] : kind === 'wave' ? ['wave', loop(200)] : kind === 'breach' ? ['breach', loop(120)] : !friendly ? ['slug', loop(140)] : p.h > 4 ? ['returned', 0] : ['bullet', 0]];
    let img = this.shotSprites.get(p);
    if (!img) this.shotSprites.set(p, img = addSprite(this, sheet, pose, 2.6));
    setPose(img, pose, p.x, p.y, p.vx < 0 ? -1 : 1);
    img.setVisible(!inBarrel(p));
    img.setTint(friendly && (kind === 'wave' || kind === 'spore') ? 0x9fe8d8 : 0xffffff);
    img.setRotation(['slug', 'returned', 'pellet'].includes(pose[0]) ? Math.atan2(p.vy, p.vx) + (p.vx < 0 ? Math.PI : 0) : 0);
  }
  private draw(delta: number) {
    const g = this.g.clear(), { scrollX: cx, scrollY: cy } = this.cameras.main, now = this.clock / 1000;
    this.scenery.draw(cx, cy, VIEW, this.clock);
    this.fixtures!.draw(this.clock - this.drawn);
    this.drawn = this.clock;
    this.fires.forEach((f, i) => f.draw(this.burns(i + 1), this.clock));
    for (const e of this.enemies) {
      e.draw();
      if (e.hp < e.maxHp && e !== this.boss) {
        g.fillStyle(0x000000, 0.6).fillRect(e.cx - 18, e.bar, 36, 4);
        g.fillStyle(0xd8574f).fillRect(e.cx - 18, e.bar, 36 * Math.max(0, e.hp) / e.maxHp, 4);
      }
    }
    this.player.draw();
    this.hazards.draw();
    for (const o of this.passers) o.draw();
    for (const c of this.corpses) {
      setPose(c.img, c.look(Math.min(1, c.t / c.ms)), c.x, c.y - c.lies, c.facing);
      c.img.clearTint().setAlpha(c.stays ? 1 : clamp(1 - (c.t - c.ms - 1200) / 600, 0, 1));
    }
    for (const b of this.booms) setPose(b.img, [b.tag, b.t / BOOMS[b.tag][0]], b.x, b.y, b.facing);
    for (const b of this.bits) b.img.setPosition(Math.round(b.x), Math.round(b.y)).setVisible(b.t > 0);
    for (const [p, img] of this.shotSprites) if (p.life <= 0 || !this.shots.includes(p)) { img.destroy(); this.shotSprites.delete(p); }
    for (const p of this.shots) this.drawShot(p);
    // Spores drifting on the air. Positions wrap around the view, so there are always a few on screen.
    for (let i = 0; i < 22; i++) {
      const u = (i * 137 + now * (4 + i % 5 * 3) + Math.sin(now * 0.6 + i) * 9 - cx * 0.9) % VIEW.w, v = (i * 71 + now * (3 + i % 4 * 2) - cy) % VIEW.h;
      const x = Math.round(cx + (u + VIEW.w) % VIEW.w), y = Math.round(cy + (v + VIEW.h) % VIEW.h);
      if (!this.solidAt(x, y)) g.fillStyle(i % 3 ? 0xa7ad5a : 0xc8f0dc, 0.45).fillRect(x, y, i % 6 ? 1 : 2, 1);
    }
    const { aim, charged, cx: hx, body } = this.player;
    if (aim > 170) for (let i = 0; i < 3; i++) {
      const x = Math.round(hx) - 10 + i * 7, y = Math.round(body.y) - 15;
      g.fillStyle(0x0b0d10).fillRect(x - 1, y - 1, 8, 6);
      g.fillStyle(charged ? (this.clock % 160 < 80 ? 0xf2f5e8 : 0x72c2b0) : aim > 170 + i * 90 ? 0x388a87 : 0x2a3137).fillRect(x, y, 6, 4);
    }
    for (const s of this.sparks) g.fillStyle(s.color).fillRect(Math.round(s.x), Math.round(s.y), s.size, s.size);
    const dead = this.fallen;
    this.hud.fade = dead ? clamp((this.deadFor - 500) / 600, 0, 1) : clamp(1 - this.born / 350, 0, 1);
    this.hud.draw(this.screen ? 0 : delta, dead);
    this.radio.draw(this.screen ? 0 : delta);
    for (const { id, img, glint, wall } of this.papers) { // the unread ones catch the light
      const read = this.taken.has(`note:${id}`), t = (this.clock + img.x * 7) % 1900;
      if (wall) img.setTint(read ? 0x8b8f92 : 0xffffff); else img.setFrame(read ? 'note-old' : 'note');
      glint.setVisible(!read && t < 360).setFrame(`glint${Math.min(3, Math.floor(t / 90))}`);
    }
    for (const h of this.hints) h.label.setText(controls.say(h.keys, h.pad, h.touch)).setAlpha(1 - this.hud.heading);
    if (this.photo) { this.hud.hide(); this.radio.hide(); this.player.hide(); }
    this.touch!.update(delta);
  }

  /** The notes read so far, in the order they lie on the way. */
  get read() { return NOTES.filter(n => this.taken.has(`note:${n.id}`)).map(n => n.id); }
  /** For the results at the end. */
  get found() {
    const all = this.world.loot.length + this.world.crates.length + this.world.cracked.length;
    const got = [...this.taken].filter(id => /^(loot|crate|wall):/.test(id)).length;
    return { got, all, secrets: this.save.secrets.length, allSecrets: SECRETS.length, notes: this.read.length, allNotes: NOTES.length, areas: AREAS.length };
  }
}
