// The voice on the radio: a box at the top of the picture, while the game goes on.
import type Phaser from 'phaser';
import type { GameScene } from './scene';
import { addProp } from './scenery';
import { INK, pinned } from './text';
import { sfx, speak } from './sfx';
import { VIEW } from './view';

const W = 366, H = 42, Y = 23;
const LETTER = 27; // ms per letter as it comes in. Afterwards it stays long enough to read it once more
const stay = (text: string) => 1700 + text.length * 26;

export class Radio {
  private readonly box: Phaser.GameObjects.NineSlice;
  private readonly set: Phaser.GameObjects.Image;
  private readonly wave: Phaser.GameObjects.Image;
  private readonly text: Phaser.GameObjects.BitmapText;
  private waiting: { id: string; text: string; heard?: () => void }[] = [];
  private t = 0;
  constructor(s: GameScene) {
    this.box = s.add.nineslice(0, Y, 'ui', 'panel', W, H, 10, 10, 10, 10).setOrigin(0).setScrollFactor(0).setDepth(10.6);
    this.set = addProp(s, 'radio0', 0, Y + H / 2 - 3).setScrollFactor(0).setDepth(10.8);
    this.wave = addProp(s, 'waves0', 0, Y + H - 5).setScrollFactor(0).setDepth(10.9);
    this.text = pinned(s, 0, Y + 10, '', 'text', INK.bright, 10.7).setLeftAlign();
  }
  /** Say something, after whatever is being said. `heard` when it has been said to the end. */
  say(id: string, texts: string[], heard: () => void) {
    if (this.waiting.some(w => w.id === id)) return; // it is just doing so
    if (!this.waiting.length) this.t = -260; // it crackles first
    this.waiting.push(...texts.map((text, i) => ({ id, text, heard: i === texts.length - 1 ? heard : undefined })));
    sfx('radio');
  }
  stop() { this.waiting = []; }
  private get parts() { return [this.box, this.set, this.wave, this.text]; }
  hide() { for (const p of this.parts) p.setVisible(false); }

  draw(ms: number) {
    if (!this.waiting.length) { this.hide(); return; }
    const { text } = this.waiting[0];
    const before = Math.floor(this.t / LETTER), all = text.length;
    this.t += ms;
    const n = Math.min(all, Math.max(0, Math.floor(this.t / LETTER))), end = all * LETTER + stay(text), talks = n < all;
    // It speaks as fast as the letters come: one syllable for each group of vowels.
    if (talks && n > 0 && n !== before && !/[aeiouy]/i.test(text[n - 2] ?? '')) speak(text[n - 1]);
    if (this.t > end) { this.waiting.shift()!.heard?.(); this.t = 0; }
    // It comes down from the top edge, and goes back up at the end.
    const x = Math.round((VIEW.w - W) / 2), last = this.waiting.length <= 1, slide = Math.round(12 * Math.max(0, -this.t / 260, last ? 1 - (end - this.t) / 200 : 0) / 3) * 3;
    const frame = Math.floor(this.t / 110);
    this.box.setPosition(x, Y - slide); this.set.setPosition(x + 23, Y + H / 2 - 3 - slide); this.wave.setPosition(x + W - 22, Y + H - 9 - slide);
    this.set.setFrame(`radio${talks ? 1 + Math.abs(frame) % 2 : 0}`);
    this.wave.setFrame(`waves${Math.abs(frame) % 4}`);
    this.text.setPosition(x + 48, Y + 10 - slide).setText(text.slice(0, n));
    for (const p of this.parts) p.setVisible(true);
    this.wave.setVisible(talks);
  }
}
