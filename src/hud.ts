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

type Img = Phaser.GameObjects.Image;
type Txt = Phaser.GameObjects.BitmapText;
const CARD = { in: 260, hold: 1700, out: 500 };

export class Hud {
  private hp: Img[] = [];
  private readonly fixed: Img[];
  private ammo: Img[] = [];
  private kits: Img[] = [];
  private readonly g: Phaser.GameObjects.Graphics;
  private readonly count: Txt;
  private readonly plus: Txt;
  private shown = -1;  // scrap as displayed, counting up to the real number
  private gain = 0;
  private gainFor = 0; // ms left of showing it
  private readonly card: { main: Txt; sub: Txt; rules: Img[]; t: number };
  private readonly boss: { frame: Phaser.GameObjects.NineSlice; name: Txt };
  private readonly prompt: { key: Img; letter: Txt; text: Txt };
  private readonly mend: { key: Img; letter: Txt }; // the button for a field kit
  private readonly quiet: Txt;
  private quietFor = 0; // ms the browser has been keeping the sound off
  private readonly died: Txt;
  private readonly veil: Phaser.GameObjects.Rectangle;
  /** 0 clear, 1 black. The scene sets it around a respawn. */
  fade = 0;
  /** How much of a heading is showing, 0 to 1. Hints in the level step back for it. */
  heading = 0;

  constructor(private s: GameScene) {
    this.g = s.add.graphics().setDepth(10.5).setScrollFactor(0);
    const pic = (name: string, x: number, y: number) => addProp(s, name, x, y).setOrigin(0).setScrollFactor(0).setDepth(11);
    this.fixed = [pic('scrap', VIEW.w - 22, 7)];
    this.count = pinned(s, VIEW.w - 26, 9, '0', 'text', INK.bright).setOrigin(1, 0);
    this.plus = pinned(s, VIEW.w - 26, 21, '', 'text', INK.gold).setOrigin(1, 0);
    this.card = {
      main: pinned(s, VIEW.w / 2, 82, '', 'title', INK.bright).setOrigin(0.5, 0), sub: pinned(s, VIEW.w / 2, 104, '', 'text', INK.gold).setOrigin(0.5, 0),
      rules: [pic('rule', 0, 86), pic('rule', 0, 86).setFlipX(true)], t: Infinity,
    };
    this.boss = {
      frame: s.add.nineslice(VIEW.w / 2 - 170, VIEW.h - 26, 'ui', 'bar', 340, 14, 5, 5, 5, 5).setOrigin(0).setScrollFactor(0).setDepth(10.4),
      name: pinned(s, VIEW.w / 2, VIEW.h - 40, 'Salvage machine', 'text', INK.bright).setOrigin(0.5, 0),
    };
    this.prompt = { key: addProp(s, 'key', 0, 0).setDepth(4.9), letter: label(s, 0, 0, 'E', 'text', INK.bright).setOrigin(0.5).setDepth(5), text: label(s, 0, 0, '', 'text', INK.bright).setOrigin(0, 0.5).setDepth(5) };
    this.mend = { key: addProp(s, 'key', 0, 13).setScrollFactor(0).setDepth(11), letter: pinned(s, 0, 13, 'E', 'text', INK.bright, 11.1).setOrigin(0.5) };
    this.quiet = pinned(s, 8, VIEW.h - 18, 'Press any key for sound');
    this.veil = s.add.rectangle(0, 0, VIEW.w, VIEW.h, 0x0b0d10).setOrigin(0).setScrollFactor(0).setDepth(10.2);
    this.died = pinned(s, VIEW.w / 2, 150, 'You died', 'title', INK.bad).setOrigin(0.5, 0);
  }

  /** Until the next draw. */
  hide() {
    const all = [...this.hp, ...this.ammo, ...this.kits, this.count, this.plus, this.card.main, this.card.sub, ...this.card.rules, this.boss.frame, this.boss.name, ...Object.values(this.prompt), ...Object.values(this.mend), this.quiet, this.veil, this.died, ...this.fixed];
    this.g.clear();
    for (const o of all) o.setVisible(false);
  }
  gained(n: number) { this.gain = (this.gainFor > 0 ? this.gain : 0) + n; this.gainFor = 1100; }
  /** A heading that fades in and out: a new area, a secret. */
  title(main: string, sub = '') {
    const { card } = this;
    card.main.setText(main.toUpperCase()); card.sub.setText(sub); card.t = 0;
    const half = Math.ceil(card.main.width / 2) + 14;
    card.rules[0].setX(VIEW.w / 2 - half - 32); card.rules[1].setX(VIEW.w / 2 + half);
  }

  draw(dt: number, dead: boolean) {
    const { s } = this, p = s.player, g = this.g.clear();
    // Health and shots
    const row = (list: Img[], n: number, x: number, y: number, step: number) => {
      while (list.length < n) list.push(addProp(s, 'hp-on', x + list.length * step, y).setOrigin(0).setScrollFactor(0).setDepth(11));
      list.forEach((o, i) => o.setX(x + i * step).setVisible(i < n)); // an upgrade can move them along
    };
    row(this.hp, s.stats.maxHp, 8, 8, 11);
    row(this.ammo, s.stats.maxAmmo, 10, 22, 6);
    row(this.kits, s.stats.kits, 14 + s.stats.maxHp * 11, 8, 13);
    this.kits.forEach((o, i) => o.setFrame(i < p.kits ? 'kit-on' : 'kit-off'));
    // Badly hurt, with a kit to spare: say which button it is.
    const x = 23 + s.stats.maxHp * 11 + s.stats.kits * 13, hurt = p.kits > 0 && p.hp <= 3 && !dead && !s.bench && !s.screen;
    this.mend.key.setX(x).setVisible(hurt); this.mend.letter.setText(controls.pad ? '+' : 'E').setX(x + 1).setVisible(hurt);
    this.quietFor = controls.pad && isBlocked() && !isMuted() ? this.quietFor + dt : 0; // some browsers want a key or a click first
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
    const a = this.heading = clamp(Math.min(card.t / CARD.in, (CARD.in + CARD.hold + CARD.out - card.t) / CARD.out), 0, 1);
    for (const o of [card.main, card.sub, ...card.rules]) o.setAlpha(Math.round(a * 5) / 5).setVisible(a > 0);

    // Boss
    const boss = s.boss && !s.boss.dead ? s.boss : null;
    this.boss.frame.setVisible(!!boss); this.boss.name.setVisible(!!boss);
    if (boss) {
      const w = Math.ceil(332 * clamp(boss.hp / boss.maxHp, 0, 1)), x = VIEW.w / 2 - 166, y = VIEW.h - 22;
      g.fillStyle(0x943039).fillRect(x, y, w, 6).fillStyle(0xc8564c).fillRect(x, y, w, 2);
      g.fillStyle(0x0b0d10).fillRect(x + 166, y, 1, 6); // it gets angry at half health
    }

    // Button hint over a camp's workbench
    const { key, letter, text } = this.prompt, at = s.bench;
    for (const o of [key, letter, text]) o.setVisible(!!at && !s.screen);
    if (at) {
      const x = Math.round(at.x), y = Math.round(at.y - 74 + Math.sin(s.clock / 260) * 1.4);
      key.setPosition(x - 32, y); letter.setText(controls.pad ? '+' : 'E').setPosition(x - 31, y); text.setText(UPGRADES.some(u => (priceOf(u, s.save.upgrades) ?? Infinity) <= scrap) ? 'Build an upgrade' : 'Workbench').setPosition(x - 21, y);
    }

    this.veil.setAlpha(Math.round(this.fade * 6) / 6).setVisible(this.fade > 0.05);
    this.died.setVisible(dead && this.fade > 0.2);
  }
}
