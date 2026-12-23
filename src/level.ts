// Joins the areas into one world. The layouts themselves are in areas/.
import type { Area } from './areas/area';
import type { Box } from './geom';
import { metro } from './areas/metro';
import { street } from './areas/street';
import { hotel } from './areas/hotel';
import { line } from './areas/line';
import { glass } from './areas/glass';
import { BOSS, scrapyard } from './areas/scrapyard';

/** An area with its place in the world: x is its left edge in tiles. */
export interface Placed extends Area { x: number }
let edge = 0;
export const AREAS: Placed[] = [metro, street, hotel, line, glass, scrapyard].map(a => { const placed = { ...a, x: edge }; edge += a.w; return placed; });
export const WORLD = { w: edge, top: Math.min(...AREAS.map(a => a.rows[0])), bottom: Math.max(...AREAS.map(a => a.rows[1])) };

/** Everything of one kind in every area, moved to world positions. */
export const gather = <V, R>(list: (a: Area) => readonly V[] | undefined, place: (v: V, a: Placed, id: string) => R): R[] =>
  AREAS.flatMap(a => (list(a) ?? []).map((v, i) => place(v, a, `${a.id}:${i}`)));
export const shift = (b: Readonly<Box>, a: Placed): Box => [b[0] + a.x, b[1], b[2], b[3]];

const yard = AREAS[AREAS.length - 1];
export const ARENA = { left: BOSS.left + yard.x, right: BOSS.right + yard.x, floor: BOSS.floor, start: BOSS.start + yard.x, door: shift(BOSS.door as unknown as Box, yard), lid: shift(BOSS.lid as unknown as Box, yard) };
/** In the order they are reached, not the order they were made in. */
export const CAMPS = gather(a => a.camps, ([x, y], a, id) => ({ id, x: x + a.x, y })).sort((a, b) => a.x - b.x);
export const areaAt = (x: number) => AREAS.find(a => x < a.x + a.w) ?? yard;
