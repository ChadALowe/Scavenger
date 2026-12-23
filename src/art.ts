import Phaser from 'phaser';
import { addProp } from './scenery';

/** Where each character's feet (or a shot's centre) sit inside its animation canvas, as a fraction. */
const ORIGIN = {
  hero: [80 / 176, 100 / 112], 'hero-hammer': [80 / 176, 100 / 112], hound: [50 / 104, 52 / 60], scavenger: [52 / 128, 78 / 88],
  brute: [100 / 224, 124 / 136], boss: [118 / 240, 160 / 176], magpie: [40 / 80, 42 / 64], warden: [56 / 136, 88 / 100], crawler: [64 / 128, 64 / 88], spitter: [64 / 128, 96 / 108],
  chandelier: [124 / 256, 168 / 224], 'chandelier-drop': [0.5, 24 / 40], begonia: [160 / 320, 170 / 190], 'begonia-head': [0.5, 0.5], 'begonia-root': [0.5, 70 / 80],
  shots: [0.5, 0.5], fx: [0.5, 0.5], spores: [52 / 104, 46 / 88], thrown: [0.5, 0.5], fire: [76 / 152, 92 / 104],
} as const;
export type Sheet = keyof typeof ORIGIN;
const url = (f: string) => `${import.meta.env.BASE_URL}art/${f}`;

export function loadArt(s: Phaser.Scene) {
  for (const k of Object.keys(ORIGIN)) s.load.aseprite(k, url(`${k}.png`), url(`${k}.json`));
}

const tags: Partial<Record<Sheet, Record<string, { from: number; to: number }>>> = {};
/** A pose is an animation tag plus progress through it, 0..1. */
export type Pose = [tag: string, at: number];
function frameName(s: Phaser.Scene, key: Sheet, [tag, at]: Pose) {
  const all = tags[key] ??= Object.fromEntries(s.cache.json.get(key).meta.frameTags.map((t: { name: string; from: number; to: number }) => [t.name, t]));
  const { from, to } = all[tag];
  return String(from + Phaser.Math.Clamp(Math.floor(at * (to - from + 1)), 0, to - from));
}
export function addSprite(s: Phaser.Scene, key: Sheet, pose: Pose, depth: number) {
  return s.add.image(0, 0, key, frameName(s, key, pose)).setDepth(depth);
}
/** Show a pose with the character's feet at (x, y). Art faces right; facing < 0 mirrors it. Another sheet changes what is worn or held. */
export function setPose(img: Phaser.GameObjects.Image, pose: Pose, x: number, y: number, facing: number, key = img.texture.key as Sheet) {
  const [ox, oy] = ORIGIN[key];
  if (key !== img.texture.key) img.setTexture(key);
  img.setFrame(frameName(img.scene, key, pose)).setPosition(Math.round(x), Math.round(y)).setFlipX(facing < 0).setOrigin(facing < 0 ? 1 - ox : ox, oy);
}
/** All white for a moment, because something has hit it, or back to normal (optionally tinted). `soft`: only brighter. White would hurt the eyes on anything big. */
export function setFlash(img: Phaser.GameObjects.Image, on: boolean, tint = 0xffffff, soft = false) {
  const { FILL, MULTIPLY, SCREEN } = Phaser.TintModes;
  img.setTint(on ? (soft ? 0x8c8478 : 0xffffff) : tint).setTintMode(on ? (soft ? SCREEN : FILL) : MULTIPLY);
}

/** A camp's fire barrel: cold until reached, then burning. */
export class Campfire {
  private flame: Phaser.GameObjects.Image;
  private glow: Phaser.GameObjects.Image;
  constructor(s: Phaser.Scene, x: number, y: number) {
    addProp(s, 'workbench', x + 52, y).setOrigin(0.5, 1).setDepth(0.6);
    this.glow = s.add.image(x, y - 24, 'metro-props', 'warm').setOrigin(0.5, 0).setFlipY(true).setOrigin(0.5, 1).setDepth(1.4).setBlendMode(Phaser.BlendModes.ADD);
    this.flame = s.add.image(x, y - 14, 'metro-props', 'flame0').setOrigin(0.5, 1).setDepth(1.55);
    s.add.image(x, y, 'metro-props', 'barrel').setOrigin(0.5, 1).setDepth(1.6);
  }
  draw(lit: boolean, clock: number) {
    this.glow.setVisible(lit);
    this.flame.setVisible(lit).setFrame(`flame${Math.floor(clock / 110) % 3}`);
  }
}
