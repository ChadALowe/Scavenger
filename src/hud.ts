// What is drawn over the game: health, shots, scrap, the boss's health, area titles and button hints.
import type Phaser from 'phaser';
import type { GameScene } from './scene';
import { VIEW } from './view';
import { controls } from './controls';
import { clamp } from './geom';
import { addProp } from './scenery';
import { INK, label, pinned } from './text';
import { UPGRADES, priceOf } from './upgrades';
import { isBlocked, isMuted } from './sfx';
import { BOMBS } from './weapons';

type Img = Phaser.GameObjects.Image;
type Txt = Phaser.GameObjects.BitmapText;
const CARD = { in: 260, hold: 1700, out: 500 };

export class Hud {
  private hp: Img[] = [];
  private readonly fixed: Img[];
  private ammo: Img[] = [];
  private kits: Img[] = [];
  private bombs: Img[] = [];
  private readonly arms: Img[]; // what the hero holds
  private readonly g: Phaser.GameObjects.Graphics;
  private readonly count: Txt;
  private readonly plus: Txt;
  private shown = -1;  // scrap as displayed, counting up to the real number
  private gain = 0;
  private gainFor = 0; // ms left of showing it
  private readonly card: { main: Txt; sub: Txt; rules: Img[]; t: number };
  private readonly boss: { frame: Phaser.GameObjects.NineSlice; name: Txt; w: number; /** ms it has been there. */ t: number };
  private readonly prompt: { key: Img; letter: Txt; text: Txt };
  private readonly mend: { key: Img; letter: Txt }; // the button for a field kit
  private readonly quiet: Txt;
  private quietFor = 0; // ms the browser has been keeping the sound off
  private readonly died: Txt;
  private readonly veil: Phaser.GameObjects.Rectangle;
  private placed = ''; // the shape of the picture everything is in place for
  /** 0 clear, 1 black. The scene sets it around a respawn. */
  fade = 0;
  /** How much of a heading is showing, 0 to 1. Hints in the level step back for it. */
  heading = 0;
  private hold = 0; // ms it stays

  constructor(private s: GameScene) {
    this.g = s.add.graphics().setDepth(10.5).setScrollFactor(0);
    const pic = (name: string, x: number, y: number) => addProp(s, name, x, y).setOrigin(0).setScrollFactor(0).setDepth(11);
    this.fixed = [pic('scrap', 0, 7)];
    this.arms = [pic('w-blade', 0, 35), pic('w-pistol', 0, 35)];
    this.count = pinned(s, 0, 9, '0', 'text', INK.bright).setOrigin(1, 0);
    this.plus = pinned(s, 0, 21, '', 'text', INK.gold).setOrigin(1, 0);
    this.card = {
      main: pinned(s, 0, 82, '', 'title', INK.bright).setOrigin(0.5, 0), sub: pinned(s, 0, 104, '', 'text', INK.gold).setOrigin(0.5, 0),
      rules: [pic('rule', 0, 86), pic('rule', 0, 86).setFlipX(true)], t: Infinity,
    };
    this.boss = {
      frame: s.add.nineslice(0, VIEW.h - 26, 'ui', 'bar', 340, 14, 5, 5, 5, 5).setOrigin(0).setScrollFactor(0).setDepth(10.4),
      name: pinned(s, 0, VIEW.h - 40, '', 'text', INK.bright).setOrigin(0.5, 0), w: 340, t: 0,
    };
    this.prompt = { key: addProp(s, 'key', 0, 0).setDepth(4.9), letter: label(s, 0, 0, 'E', 'text', INK.bright).setOrigin(0.5).setDepth(5), text: label(s, 0, 0, '', 'text', INK.bright).setOrigin(0, 0.5).setDepth(5) };
    this.mend = { key: addProp(s, 'key', 0, 13).setScrollFactor(0).setDepth(11), letter: pinned(s, 0, 13, 'E', 'text', INK.bright, 11.1).setOrigin(0.5) };
    this.quiet = pinned(s, 0, VIEW.h - 18, 'Press any key for sound');
    this.veil = s.add.rectangle(0, 0, VIEW.w, VIEW.h, 0x0b0d10).setOrigin(0).setScrollFactor(0).setDepth(10.2);
    this.died = pinned(s, 0, 150, 'You died', 'title', INK.bad).setOrigin(0.5, 0);
  }

  /** Put everything where it belongs in a picture of this shape. On a phone it leaves room for the camera, round corners and the pause button. */
  private place() {
    const { w, h, left, right } = VIEW, touch = controls.by === 'touch', shape = [w, left, right, touch].join();
    if (shape === this.placed) return;
    this.placed = shape;
    const edge = w - right - (touch ? 40 : 0), { boss, card } = this;
    this.fixed[0].setX(edge - 22); this.count.setX(edge - 26); this.plus.setX(edge - 26);
    for (const o of [card.main, card.sub, boss.name, this.died]) o.setX(w / 2);
    boss.w = touch && w < 720 ? 270 : 340; // between the thumbs
    boss.frame.setX(w / 2 - boss.w / 2).setSize(boss.w, 14);
    this.quiet.setX(8 + left);
    this.veil.setSize(w, h);
    this.rules();
  }
  /** The two lines beside a heading. */
  private rules() {
    const { main, rules } = this.card, half = Math.ceil(main.width / 2) + 14;
    rules[0].setX(VIEW.w / 2 - half - 32); rules[1].setX(VIEW.w / 2 + half);
  }

  /** Until the next draw. */
  hide() {
    const all = [...this.hp, ...this.ammo, ...this.kits, ...this.bombs, ...this.arms, this.count, this.plus, this.card.main, this.card.sub, ...this.card.rules, this.boss.frame, this.boss.name, ...Object.values(this.prompt), ...Object.values(this.mend), this.quiet, this.veil, this.died, ...this.fixed];
    this.g.clear();
    for (const o of all) o.setVisible(false);
  }
  gained(n: number) { this.gain = (this.gainFor > 0 ? this.gain : 0) + n; this.gainFor = 1100; }
  /** A heading that fades in and out: a new area, a secret. */
  title(main: string, sub = '') {
    const { card } = this;
    card.main.setText(main.toUpperCase()); card.sub.setText(sub); card.t = 0;
    this.hold = CARD.hold + Math.max(0, sub.length - 12) * 40; // time to read it
    this.rules();
  }

  draw(dt: number, dead: boolean) {
    const { s } = this, p = s.player, g = this.g.clear(), { by } = controls, left = VIEW.left;
    this.place();
    // Health and shots
    const row = (list: Img[], n: number, x: number, y: number, step: number) => {
      while (list.length < n) list.push(addProp(s, 'hp-on', x + list.length * step, y).setOrigin(0).setScrollFactor(0).setDepth(11));
      list.forEach((o, i) => o.setX(x + i * step).setVisible(i < n)); // an upgrade can move them along
    };
    row(this.hp, s.stats.maxHp, 8 + left, 8, 11);
    row(this.ammo, s.stats.maxAmmo, 10 + left, 22, 6);
    row(this.kits, s.stats.kits, 14 + left + s.stats.maxHp * 11, 8, 13);
    this.kits.forEach((o, i) => o.setFrame(i < p.kits ? 'kit-on' : 'kit-off'));
    // Once there is a choice: the weapons in hand, and firebombs
    const choice = s.owns('hammer') || s.owns('shotgun');
    this.arms.forEach((o, i) => o.setFrame(i ? (p.shotgun ? 'w-shotgun' : 'w-pistol') : p.hammer ? 'w-hammer' : 'w-blade').setX(9 + left + i * 34).setVisible(choice));
    row(this.bombs, s.owns('bombs') ? BOMBS.most : 0, left + (choice ? 80 : 10), 35, 12);
    this.bombs.forEach((o, i) => o.setFrame(i < p.bombs ? 'bomb-on' : 'bomb-off'));
    // Badly hurt, with a kit to spare: say which button it is. The on-screen one shows up by itself.
    const x = 23 + left + s.stats.maxHp * 11 + s.stats.kits * 13, hurt = p.kits > 0 && p.hp <= 3 && !dead && !s.bench && !s.note && !s.screen && by !== 'touch';
    this.mend.key.setX(x).setVisible(hurt); this.mend.letter.setText(by === 'pad' ? '+' : 'E').setX(x + 1).setVisible(hurt);
    this.quietFor = by === 'pad' && isBlocked() && !isMuted() ? this.quietFor + dt : 0; // some browsers want a key or a click first
    this.quiet.setVisible(this.quietFor > 600);
    const low = p.hp <= 2 && !dead && Math.floor(s.clock / 260) % 2 === 0;
    const fading = p.pale > 0 && (p.paleFor > 1500 || Math.floor(p.paleFor / 130) % 2 === 0); // about to be lost for good
    this.hp.forEach((o, i) => o.setFrame(i >= p.hp ? (i < p.hp + p.pale && fading ? 'hp-pale' : 'hp-off') : i >= 6 ? 'hp-more' : 'hp-on').setTint(low && i < p.hp ? 0xffb0a0 : 0xffffff));
    this.ammo.forEach((o, i) => o.setFrame(i < p.ammo ? 'ammo-on' : 'ammo-off'));

    // Scrap
    const scrap = s.save.scrap;
    if (this.shown < 0 || this.shown > scrap) this.shown = scrap; else this.shown = Math.min(scrap, this.shown + Math.max(1, Math.floor((scrap - this.shown) / 8)));
    this.count.setText(String(this.shown)).setVisible(true); this.plus.setVisible(true);
    for (const o of this.fixed) o.setVisible(true);
    this.gainFor -= dt;
    this.plus.setText(this.gainFor > 0 ? `+${this.gain}` : '').setAlpha(clamp(this.gainFor / 300, 0, 1));

    // Heading
    const { card } = this;
    card.t = dead ? Infinity : card.t + dt;
    const a = this.heading = clamp(Math.min(card.t / CARD.in, (CARD.in + this.hold + CARD.out - card.t) / CARD.out), 0, 1);
    for (const o of [card.main, card.sub, ...card.rules]) o.setAlpha(Math.round(a * 5) / 5).setVisible(a > 0);

    // Boss
    const boss = s.boss && !s.boss.dead ? s.boss : null;
    this.boss.frame.setVisible(!!boss); this.boss.name.setVisible(!!boss);
    this.boss.t = boss ? this.boss.t + dt : 0;
    if (boss) {
      this.boss.name.setText(boss.title);
      const all = this.boss.w - 8, w = Math.ceil(all * clamp(boss.hp / boss.maxHp, 0, clamp(this.boss.t / 900 - 0.2, 0, 1))), x = VIEW.w / 2 - all / 2, y = VIEW.h - 22;
      g.fillStyle(0x943039).fillRect(x, y, w, 6).fillStyle(0xc8564c).fillRect(x, y, w, 2);
      g.fillStyle(0x0b0d10).fillRect(x + all / 2, y, 1, 6); // it gets angry at half health
    }

    // Button hint over a camp's workbench or a note
    const { key, letter, text } = this.prompt, at = s.bench ?? s.note;
    for (const o of [key, letter]) o.setVisible(!!at && !s.screen && by !== 'touch');
    text.setVisible(!!at && !s.screen);
    if (at) {
      const x = Math.round(at.x), y = Math.round(at.y - 74 + Math.sin(s.clock / 260) * 1.4);
      key.setPosition(x - 32, y); letter.setText(by === 'pad' ? '+' : 'E').setPosition(x - 31, y); text.setText(s.note ? 'Read' : UPGRADES.some(u => (priceOf(u, s.save.upgrades) ?? Infinity) <= scrap) ? 'Build an upgrade' : 'Workbench'); text.setPosition(by === 'touch' ? x - Math.round(text.width / 2) : x - 21, y);
    }

    this.veil.setAlpha(Math.round(this.fade * 6) / 6).setVisible(this.fade > 0.05);
    this.died.setVisible(dead && this.fade > 0.2);
  }
}
