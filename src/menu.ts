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
  /** A plate from the "ui" sheet, stretched between its corners. */
  plate(name: string, x: number, y: number, w: number, h: number, corner = 10) {
    return this.keep(this.s.add.nineslice(x, y, 'ui', name, w, h, corner, corner, corner, corner).setOrigin(0).setScrollFactor(0).setDepth(this.depth + 1));
  }
  /** Darkens the game behind it. */
  shade(alpha: number) {
    const { width, height } = this.s.scale;
    return this.keep(this.s.add.rectangle(0, 0, width, height, 0x0b0d10, alpha).setOrigin(0).setScrollFactor(0).setDepth(this.depth));
  }
  destroy() { for (const p of this.parts) p.destroy(); this.parts.length = 0; }
}

export interface Item { text: string; act: () => void; /** Shown at the right of the line. */ value?: () => string; /** Has to be chosen twice; this text replaces the first one. */ sure?: string }

/** A list to choose from with keys, gamepad or mouse. */
export class List {
  private at = 0;
  private asked = -1;
  private readonly rows: { label: Phaser.GameObjects.BitmapText; value: Phaser.GameObjects.BitmapText }[];
  private readonly arrow: Phaser.GameObjects.Image;
  constructor(page: Page, private items: Item[], private x: number, private y: number, private w: number, private step = 18) {
    this.rows = items.map((item, i) => ({ label: page.text(x + 14, y + i * step, item.text), value: page.text(x + w, y + i * step, '').setOrigin(1, 0) }));
    this.arrow = page.pic('arrow', x, y).setOrigin(0, 0);
    this.draw();
  }
  update() {
    const move = (d: number) => { this.at = (this.at + d + this.items.length) % this.items.length; this.asked = -1; sfx.pick(); };
    const { x, y, moved } = controls.mouse, over = x >= this.x - 6 && x < this.x + this.w + 6 ? Math.floor((y - this.y + 4) / this.step) : -1;
    if (moved && over >= 0 && over < this.items.length && over !== this.at) move(over - this.at);
    for (const k of controls.menu.splice(0)) {
      if (k === 'up') move(-1);
      else if (k === 'down') move(1);
      else if (k === 'ok' || (k === 'click' && over === this.at)) {
        const item = this.items[this.at];
        if (item.sure && this.asked !== this.at) { this.asked = this.at; sfx.pick(); } else { this.asked = -1; sfx.pick(); item.act(); return; }
      }
    }
    this.draw();
  }
  private draw() {
    this.rows.forEach(({ label, value }, i) => {
      const { text, sure, value: get } = this.items[i];
      label.setText(this.asked === i ? sure! : text).setTint(i === this.at ? INK.bright : INK.dim);
      value.setText(get?.() ?? '').setTint(i === this.at ? INK.gold : INK.dim);
    });
    this.arrow.setY(this.y + this.at * this.step - 1);
  }
}
