// Text in the game's own pixel fonts. Letters are slices of art/font-*.aseprite, named after their characters.
import type Phaser from 'phaser';

/** `ink` is `text` without an outline, for writing on paper. */
export type Font = 'text' | 'title' | 'ink';
/** Gap between letters, width of a space and line height, in px. */
const SET = { text: { gap: 1, space: 3, line: 12 }, ink: { gap: 1, space: 3, line: 12 }, title: { gap: 3, space: 7, line: 20 } };
const NAMED: Record<string, string> = { 'x-': '×', '->': '→', '<-': '←' };
export const INK = { plain: 0xc3cdc9, bright: 0xf2f5e8, dim: 0x8b989d, gold: 0xffe3a0, good: 0x72c2b0, bad: 0xc8564c };
const url = (f: string) => `${import.meta.env.BASE_URL}art/${f}`;

export function loadFonts(s: Phaser.Scene) {
  for (const f of Object.keys(SET)) { s.load.image(`font-${f}`, url(`font-${f}.png`)); s.load.json(`font-${f}`, url(`font-${f}.json`)); }
}
export function makeFonts(s: Phaser.Scene) {
  for (const [f, { gap, space, line }] of Object.entries(SET)) {
    const key = `font-${f}`, sheet = s.textures.get(key).getSourceImage();
    const glyph = (x: number, y: number, w: number, h: number, advance: number) => ({
      x, y, width: w, height: h, centerX: w / 2, centerY: h / 2, xOffset: 0, yOffset: 0, xAdvance: advance, data: {}, kerning: {},
      u0: x / sheet.width, v0: 1 - y / sheet.height, u1: (x + w) / sheet.width, v1: 1 - (y + h) / sheet.height,
    });
    const chars: Record<number, object> = { 32: glyph(0, 0, 0, 0, space + gap) };
    for (const { name, keys } of s.cache.json.get(key).meta.slices as { name: string; keys: { bounds: { x: number; y: number; w: number; h: number } }[] }[]) {
      const { x, y, w, h } = keys[0].bounds; // includes a 1px outline all round
      chars[(NAMED[name] ?? name).charCodeAt(0)] = glyph(x, y, w, h, w - 2 + gap);
    }
    s.cache.bitmapFont.add(key, { data: { retroFont: true, font: key, size: line, lineHeight: line, chars }, texture: key, frame: null });
  }
}
/** Text with its lines centred on each other. (x, y) is its top left until the origin is changed. */
export function label(s: Phaser.Scene, x: number, y: number, text = '', font: Font = 'text', color = INK.plain) {
  return s.add.bitmapText(x, y, `font-${font}`, font === 'title' ? text.toUpperCase() : text, undefined, 1).setTint(color);
}
/** Text pinned to the screen. */
export const pinned = (s: Phaser.Scene, x: number, y: number, text = '', font: Font = 'text', color = INK.plain, depth = 11) =>
  label(s, x, y, text, font, color).setScrollFactor(0).setDepth(depth);
