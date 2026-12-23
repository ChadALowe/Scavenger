// The story in pictures, before the game and after it. Each has two layers that slide against each other very slowly.
import type Phaser from 'phaser';
import type { GameScene } from './scene';
import type { Screen } from './screens';
import type { TuneId } from './sound/tunes';
import { controls, type MenuKey } from './controls';
import { clamp } from './geom';
import { Page } from './menu';
import { INK } from './text';
import { VIEW } from './view';
import type { Slide } from './story';

const WIDTH = 940;                // of the pictures: a little more than the widest screen
const FADE = 520, SOON = 350;     // ms to fade in or out, and until a button counts
const BAND = 76;                  // the dark strip for the text, px
const time = ({ text, lights }: Slide) => 3200 + text.length * 58 + (lights ? 2500 : 0);
const layers = ({ picture: n, lights }: Slide) => [`tale-${n}`, `tale-${n}f`, ...(lights ? [`tale-${n}l`] : [])];

/** Whether a layer has arrived. The one with the lamps comes with a list of where each is. */
const here = (s: Phaser.Scene, k: string) => s.textures.exists(k) && (!k.endsWith('l') || s.cache.json.exists(k));

/** Get the pictures. They are only loaded when it is time for them. */
export function fetchTale(s: Phaser.Scene, slides: Slide[]) {
  const url = (f: string) => `${import.meta.env.BASE_URL}art/${f}`;
  let any = false;
  for (const slide of slides) for (const k of layers(slide)) if (!here(s, k)) {
    any = true;
    if (!s.textures.exists(k)) s.load.image(k, url(`${k}.png`));
    if (k.endsWith('l') && !s.cache.json.exists(k)) s.load.json(k, url(`${k}.json`));
  }
  return any;
}

/** Shows pictures one after the other, then whatever comes next. Any button goes on, Esc skips the rest. */
export function tale(slides: Slide[], tune: TuneId, next: (s: GameScene) => void) {
  const at = { slide: 0, t: 0, out: -1, waited: 0 }; // kept out here: a change of screen size makes the screen again, but must not start the story again
  return (s: GameScene): Screen => {
    const page = new Page(s, 30), mid = VIEW.w / 2, slack = (WIDTH - VIEW.w) / 2, touch = controls.by === 'touch';
    if (fetchTale(s, slides)) s.load.start();
    const black = page.shade(1);
    let shown = -1, back: Phaser.GameObjects.Image | null = null, front: Phaser.GameObjects.Image | null = null, lamps: Phaser.GameObjects.Image[] = [];
    page.keep(s.add.rectangle(0, VIEW.h - BAND, VIEW.w, BAND, 0x0b0d10, 0.74).setOrigin(0).setScrollFactor(0).setDepth(31.5));
    page.keep(s.add.rectangle(0, VIEW.h - BAND - 6, VIEW.w, 6, 0x0b0d10, 0.4).setOrigin(0).setScrollFactor(0).setDepth(31.5));
    const text = page.text(mid, VIEW.h - 60, '', INK.bright).setOrigin(0.5, 0);
    const name = page.text(mid, 74, 'Scavenger', INK.bright, 'title').setOrigin(0.5, 0).setScale(3);
    const veil = page.keep(s.add.rectangle(0, 0, VIEW.w, VIEW.h, 0x0b0d10).setOrigin(0).setScrollFactor(0).setDepth(33));
    // Thumbs get something to tap for it.
    const skip = { x: VIEW.w - VIEW.right - 78, y: 10, w: 70, h: 32 };
    if (touch) page.plate('slot', skip.x, skip.y, skip.w, skip.h).setDepth(34);
    const how = page.text(touch ? skip.x + skip.w / 2 : VIEW.w - 12, touch ? skip.y + 11 : VIEW.h - 16, '', touch ? INK.bright : INK.dim).setOrigin(touch ? 0.5 : 1, 0).setDepth(34);
    /** Only what the screen says: Dodge is also `back`, and somebody may still be dodging when the ending begins. */
    const quits = (k: MenuKey) => k === 'pause' || (k === 'click' && touch && controls.mouse.x > skip.x - 10 && controls.mouse.y < skip.y + skip.h + 10);

    /** The pictures of this slide, as soon as they have arrived. */
    const open = (slide: Slide) => {
      shown = at.slide;
      for (const o of [back, front, ...lamps]) o?.destroy();
      const [far, near, lit] = layers(slide);
      const layer = (k: string, depth: number) => (here(s, k) ? page.keep(s.add.image(0, 0, k).setOrigin(0).setScrollFactor(0).setDepth(depth)) : null);
      back = layer(far, 30.5); front = layer(near, 31);
      lamps = !lit || !here(s, lit) ? [] : (s.cache.json.get(lit).meta.slices as { name: string; keys: { bounds: { x: number; y: number; w: number; h: number } }[] }[]).map(({ name, keys }) => {
        const { x, y, w, h } = keys[0].bounds, sheet = s.textures.get(lit);
        if (!sheet.has(name)) sheet.add(name, 0, x, y, w, h);
        return page.keep(s.add.image(0, 0, lit, name).setOrigin(0).setScrollFactor(0).setDepth(30.6).setData({ x, y }));
      });
      text.setText(slide.text);
    };
    const end = () => {
      page.destroy();
      for (const k of slides.flatMap(layers)) if (s.textures.exists(k)) s.textures.remove(k); // a phone needs the memory for the game
      next(s);
    };
    const draw = () => {
      const slide = slides[at.slide], ms = time(slide), way = at.slide % 2 ? 1 : -1, k = clamp(at.t / ms, 0, 1) * 2 - 1;
      const step = (a: number) => Math.round(clamp(a, 0, 1) * 8) / 8;
      const x = Math.round(way * k * Math.min(11, slack) - slack);
      back?.setX(x);
      front?.setX(Math.round(way * k * Math.min(30, slack) - slack));
      lamps.forEach((l, i) => l.setPosition(x + l.getData('x'), l.getData('y')).setVisible(at.t > 1500 + (ms - 4200) * i / lamps.length));
      text.setAlpha(step((at.t - 500) / 500));
      name.setVisible(!!slide.title).setAlpha(step((at.t - 900) / 700));
      how.setText(controls.say('Enter: go on     Esc: skip', 'A: go on     Start: skip', 'Skip')).setAlpha(touch || at.slide || at.t > 1500 ? 1 : 0);
      veil.setAlpha(at.out >= 0 ? step(at.out / FADE) : step(1 - at.t / FADE));
      black.setVisible(true);
    };
    draw();
    return {
      tune,
      update(ms) {
        if (s.away) { controls.menu.length = 0; return; } // it waits
        const slide = slides[at.slide];
        if (shown !== at.slide) {
          // A slow line: wait for the picture, but not forever.
          if (!layers(slide).every(k => here(s, k)) && (at.waited += ms) < 6000) { if (controls.menu.splice(0).some(quits)) end(); return; }
          open(slide);
        }
        let on = false;
        for (const k of controls.menu.splice(0)) {
          if (quits(k)) { end(); return; }
          if ((k === 'ok' || k === 'click') && at.t > SOON) on = true;
        }
        at.t += ms;
        if (at.out < 0 && (on || at.t > time(slide))) at.out = 0;
        if (at.out >= 0 && (at.out += ms) > FADE) {
          if (at.slide === slides.length - 1) { end(); return; }
          at.slide++; at.t = 0; at.out = -1;
          return; // the next picture opens black
        }
        draw();
      },
      destroy() { page.destroy(); },
    };
  };
}
