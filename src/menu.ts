// Panels and lists for the pause menu, the workbench and the results.
import Phaser from 'phaser';
import { controls } from './controls';
import { addProp } from './scenery';
import { INK, pinned, type Font } from './text';
import { sfx } from './sfx';

/** Everything on one screen-sized panel, so it can be shown and removed together. */
export class Page {
  private readonly parts: Phaser.GameObjects.GameObject[] = [];
  constructor(readonly s: Phaser.Scene, readonly depth = 20) {}
  keep<T extends Phaser.GameObjects.GameObject>(o: T) { this.parts.push(o); return o; }
  text(x: number, y: number, text: string, color = INK.plain, font: Font = 'text') { return this.keep(pinned(this.s, x, y, text, font, color, this.depth + 2)); }
  pic(name: string, x: number, y: number) { return this.keep(addProp(this.s, name, x, y).setScrollFactor(0).setDepth(this.depth + 2)); }
  /** A plate from the "ui" sheet, or another one, stretched between its corners. */
  plate(name: string, x: number, y: number, w: number, h: number, corner = 10, sheet = 'ui') {
    return this.keep(this.s.add.nineslice(x, y, sheet, name, w, h, corner, corner, corner, corner).setOrigin(0).setScrollFactor(0).setDepth(this.depth + 1));
  }
  /** Darkens the game behind it. */
  shade(alpha: number) {
    const { width, height } = this.s.scale;
    return this.keep(this.s.add.rectangle(0, 0, width, height, 0x0b0d10, alpha).setOrigin(0).setScrollFactor(0).setDepth(this.depth));
  }
  destroy() { for (const p of this.parts) p.destroy(); this.parts.length = 0; }
}

/** Whether the last tap was outside a panel. On a phone that closes it. */
export const beside = (x: number, y: number, w: number, h: number) => { const { mouse: m, menu } = controls; return menu.includes('click') && (m.x < x || m.y < y || m.x > x + w || m.y > y + h); };

export interface Item { text: string; act: () => void; /** Shown at the right of the line. */ value?: () => string; /** Has to be chosen twice; this text replaces the first one. */ sure?: string; /** Left and right change it. */ turn?: (by: number) => void }

/** A list to choose from with keys, gamepad or mouse. With a wide `step` its lines are big enough for thumbs. */
export class List {
  private at = 0;
  private asked = -1;
  private readonly rows: { label: Phaser.GameObjects.BitmapText; value: Phaser.GameObjects.BitmapText }[];
  private readonly arrow: Phaser.GameObjects.Image;
  private readonly big: boolean;
  private readonly lift: number; // from the top of a line to its text
  constructor(page: Page, private items: Item[], private x: number, private y: number, private w: number, private step = 18) {
    this.big = step > 24; this.lift = this.big ? Math.floor((step - 16) / 2) : 4;
    const font = this.big ? 'title' : 'text';
    if (this.big) items.forEach((_, i) => page.plate('slot', x - 6, y + i * step - this.lift + 2, w + 14, step - 4));
    this.rows = items.map((item, i) => ({ label: page.text(x + 14, y + i * step, item.text, INK.plain, font), value: page.text(x + w - (this.big ? 4 : 0), y + i * step, '', INK.plain, font).setOrigin(1, 0) }));
    this.arrow = page.pic('arrow', x, y).setOrigin(0, 0);
    this.draw();
  }
  update() {
    const move = (d: number) => { this.at = (this.at + d + this.items.length) % this.items.length; this.asked = -1; sfx('pick'); };
    const { x, y, moved } = controls.mouse, over = x >= this.x - 6 && x < this.x + this.w + 6 ? Math.floor((y - this.y + this.lift) / this.step) : -1;
    if (moved && over >= 0 && over < this.items.length && over !== this.at) move(over - this.at);
    for (const k of controls.menu.splice(0)) {
      if (k === 'up') move(-1);
      else if (k === 'down') move(1);
      else if (k === 'left' || k === 'right') this.items[this.at].turn?.(k === 'left' ? -1 : 1);
      else if (k === 'ok' || (k === 'click' && over === this.at)) {
        const item = this.items[this.at];
        if (item.sure && this.asked !== this.at) { this.asked = this.at; sfx('pick'); } else { this.asked = -1; sfx('ok'); item.act(); return; }
      }
    }
    this.draw();
  }
  private draw() {
    const write = (t: string) => (this.big ? t.toUpperCase() : t);
    this.rows.forEach(({ label, value }, i) => {
      const { text, sure, value: get } = this.items[i];
      label.setText(write(this.asked === i ? sure! : text)).setTint(i === this.at ? INK.bright : INK.dim);
      value.setText(write(get?.() ?? '')).setTint(i === this.at ? INK.gold : INK.dim);
    });
    this.arrow.setY(this.y + this.at * this.step + (this.big ? 2 : -1));
  }
}
