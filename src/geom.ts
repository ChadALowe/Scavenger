export const TILE = 32;
/** Tile units: left, top, width, height. */
export type Box = [x: number, y: number, w: number, h: number];
export interface Rect { x: number; y: number; w: number; h: number } // px, top-left origin
export const px = (b: Box): Rect => ({ x: b[0] * TILE, y: b[1] * TILE, w: b[2] * TILE, h: b[3] * TILE });
export const hits = (a: Rect, b: Rect) =>
  a.x < b.x + b.w && a.x + a.w > b.x && a.y < b.y + b.h && a.y + a.h > b.y;
export const clamp = (v: number, lo: number, hi: number) => Math.min(hi, Math.max(lo, v));
/** Move v toward target by at most step. */
export const approach = (v: number, target: number, step: number) =>
  v < target ? Math.min(target, v + step) : Math.max(target, v - step);
