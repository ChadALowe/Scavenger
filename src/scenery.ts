// Everything in the world that never changes: backdrops, terrain, water, decorations and light.
import Phaser from 'phaser';
import type { Grid } from './body';
import type { Backdrop, Prop } from './areas/area';
import { TILE, clamp, type Box } from './geom';
import { AREAS, WORLD, type Placed } from './level';

// Every tile sheet is 8 tiles wide and repeats every 8 columns. Its rows:
const COLS = 8, ROW = { fill: 0, top: 1, under: 2, edges: 3, hanging: 4, decals: 5, top2: 6, fill2: 7, platform: 8 };
const url = (f: string) => `${import.meta.env.BASE_URL}art/${f}`;
const TILE_SHEETS = [...new Set(AREAS.map(a => a.look.tiles))];
const PROP_SHEETS = [...new Set(['kit', 'ui', 'touch', 'marks', ...AREAS.flatMap(a => a.look.sheets ?? [])])];
const PICTURES = [...new Set(AREAS.flatMap(a => [...a.look.backdrops.map(b => b.image), ...a.look.pictures ?? []]))];

export function loadScenery(s: Phaser.Scene) {
  for (const k of [...TILE_SHEETS, ...PICTURES]) s.load.image(k, url(`${k}.png`));
  for (const k of PROP_SHEETS) { s.load.image(k, url(`${k}.png`)); s.load.json(k, url(`${k}.json`)); }
  s.load.spritesheet('water', url('metro-water.png'), { frameWidth: 32, frameHeight: 64 });
}

/** Cuts the decoration sheets into named pictures, using the slices drawn in Aseprite. */
const sheetOf = new Map<string, string>();
function cutProps(s: Phaser.Scene) {
  for (const sheet of PROP_SHEETS) {
    const texture = s.textures.get(sheet);
    for (const { name, keys } of s.cache.json.get(sheet).meta.slices as { name: string; keys: { bounds: { x: number; y: number; w: number; h: number } }[] }[]) {
      const { x, y, w, h } = keys[0].bounds;
      if (!texture.has(name)) texture.add(name, 0, x, y, w, h);
      sheetOf.set(name, sheet);
    }
  }
}
export function addProp(s: Phaser.Scene, name: string, x: number, y: number) {
  const sheet = sheetOf.get(name);
  return sheet ? s.add.image(x, y, sheet, name) : s.add.image(x, y, name);
}
/** One tile of a tile sheet as a picture of its own, for things that move. */
export function tilePiece(s: Phaser.Scene, sheet: string, row: number, col: number) {
  const name = `${row}/${col}`, texture = s.textures.get(sheet);
  if (!texture.has(name)) texture.add(name, 0, col * TILE, row * TILE, TILE, TILE);
  return s.add.image(0, 0, sheet, name);
}

const hash = (x: number, y: number) => { const n = Math.sin(x * 12.9898 + y * 78.233) * 43758.5453; return n - Math.floor(n); };
const inside = (b: readonly number[], x: number, y: number) => x >= b[0] && x < b[0] + b[2] && y >= b[1] && y < b[1] + b[3];

interface Layer { sprite: Phaser.GameObjects.TileSprite; look: Backdrop; area: Placed; h: number }
type Terrain = Record<'ground' | 'decals' | 'left' | 'right' | 'back' | 'front', Phaser.Tilemaps.TilemapLayer>;

export class Scenery {
  private layers: Layer[] = [];
  private terrain = new Map<Placed, Terrain>();
  private flickering: { img: Phaser.GameObjects.Image; on: string; off: string }[] = [];
  private shams: { area: string; img: Phaser.GameObjects.Image; name: string; peep: string }[] = [];

  constructor(private s: Phaser.Scene, private grid: Grid) {
    cutProps(s);
    for (const a of AREAS) {
      a.look.backdrops.forEach((look, i) => {
        const h = s.textures.get(look.image).getSourceImage().height;
        const sprite = s.add.tileSprite(0, 0, 8, 8, look.image).setOrigin(0).setDepth(look.front ? 2.8 : -2 + i * 0.05).setAlpha(look.alpha ?? 1).setTint(look.tint ?? 0xffffff);
        this.layers.push({ sprite, look, area: a, h });
      });
      if (a.look.above !== undefined) s.add.rectangle(a.x * TILE, (a.rows[0] - 8) * TILE, a.w * TILE, 8 * TILE, a.look.above).setOrigin(0).setDepth(-2.1);
      this.build(a);
      for (const w of a.water ?? []) this.water([w[0] + a.x, w[1], w[2], w[3]]);
      for (const [x, y, w, h] of a.spikes ?? []) for (let i = 0; i < w; i++) addProp(s, `spikes${(x + i) % 3}`, (x + a.x + i) * TILE, (y + h) * TILE).setOrigin(0, 1).setDepth(1.05);
      for (const p of a.look.props ?? []) this.prop(a, p);
      for (const [kind, x, y, tall] of a.look.lights ?? []) this.light(kind, (x + a.x) * TILE, y * TILE, tall);
    }
  }

  /** Show or hide what a boss pretends to be, before and after it has woken. */
  mask(area: string, on: boolean) { for (const s of this.shams) if (s.area === area) s.img.setVisible(on); }

  /** Follow a new life's grid, where broken walls may be whole again. */
  use(grid: Grid) { this.grid = grid; }

  /** Slide the backdrops with the camera. Each is cut off exactly at its area's edges. */
  draw(camX: number, camY: number, view: { w: number; h: number }, clock: number) {
    for (const { sprite, look, area, h } of this.layers) {
      const [top, bottom] = look.only ? [look.only[1], look.only[1] + look.only[3]] : area.look.window ?? area.rows, level = (area.look.level ?? 0) * TILE;
      const [more, less] = area.look.reach ?? [0, 0], from = area.x + (look.only ? look.only[0] : -more), to = look.only ? from + look.only[2] : area.x + area.w + less;
      const left = Math.max(from * TILE, camX), right = Math.min(to * TILE, camX + view.w);
      const edge = Math.round(look.top * TILE + (camY - level) * (1 - (look.y ?? 1)));
      const y0 = Math.max(edge, camY, top * TILE), y1 = Math.min(edge + h, camY + view.h, bottom * TILE);
      sprite.setVisible(right > left && y1 > y0);
      if (!sprite.visible) continue;
      sprite.setPosition(left, y0).setSize(right - left, y1 - y0);
      const slide = Math.round((camX - area.x * TILE) * look.x + (look.shift ?? 0) + clock / 1000 * (look.drift ?? 0));
      sprite.setTilePosition(left - camX + slide, y0 - edge);
    }
    // Bad contact: steady for a while, then a second of stutter.
    for (const { img, on, off } of this.flickering) img.setFrame(hash(Math.floor(clock / 1100), 7) < 0.3 && hash(Math.floor(clock / 70), 3) < 0.55 ? off : on);
    for (const { img, name, peep } of this.shams) if (peep !== name) img.setTexture(hash(Math.floor(clock / 800), 11) < 0.15 ? peep : name); // was that a pair of eyes?
  }

  private build(a: Placed) {
    const [top, bottom] = a.rows;
    const map = this.s.make.tilemap({ tileWidth: TILE, tileHeight: TILE, width: a.w, height: bottom - top });
    const set = map.addTilesetImage(a.look.tiles)!;
    const layer = (name: string, depth: number) => map.createBlankLayer(name, set, a.x * TILE, top * TILE)!.setDepth(depth);
    this.terrain.set(a, {
      ground: layer('ground', 1.1), decals: layer('decals', 1.15), left: layer('left', 1.2), right: layer('right', 1.2),
      back: layer('back', 1.6), front: layer('front', 2.7), // plants behind and in front of the hero
    });
    for (let y = top; y < bottom; y++) for (let x = a.x; x < a.x + a.w; x++) this.tile(a, x, y);
    for (const [x, y, w, bare] of a.platforms ?? []) if (!bare) for (let i = 0; i < w; i++)
      this.terrain.get(a)!.ground.putTileAt(ROW.platform * COLS + (i === 0 ? 0 : i === w - 1 ? 7 : 1 + (x + i) % 6), x + i, y - top);
  }

  /** Draw the tiles in and around a box again, after a wall there was broken. */
  refresh([x, y, w, h]: Box) {
    for (const a of AREAS) for (let j = Math.max(a.rows[0], y - 2); j < Math.min(a.rows[1], y + h + 2); j++)
      for (let i = Math.max(a.x, x - 2); i < Math.min(a.x + a.w, x + w + 2); i++) this.tile(a, i, j, true);
  }

  /** The tiles of one square. World position in tiles. */
  private tile(a: Placed, x: number, y: number, again = false) {
    const { second = [], hidden = [], standing = [], plain, plants = 0.5 } = a.look, [top, bottom] = a.rows, i = x - a.x;
    const t = this.terrain.get(a)!, full = (x: number, y: number) => y >= WORLD.bottom || this.grid.at(x, y);
    const put = (l: Phaser.Tilemaps.TilemapLayer, row: number, col: number, dy = 0) => { if (y + dy >= top && y + dy < bottom) l.putTileAt(row * COLS + col, i, y + dy - top); };
    if (again) { // leave plants that belong to neighbours alone
      for (const l of [t.decals, t.left, t.right]) l.removeTileAt(i, y - top);
      if (!full(x, y)) { if (!(a.platforms ?? []).some(p => y === p[1] && i >= p[0] && i < p[0] + p[2])) t.ground.removeTileAt(i, y - top); if (!full(x, y + 1)) { t.back.removeTileAt(i, y - top); t.front.removeTileAt(i, y - top); } }
    }
    if (!full(x, y) || hidden.some(b => inside(b, i, y))) return;
    // To the ground, whatever stands on it is air.
    const stands = (y: number) => standing.some(b => inside(b, i, y)), above = (y1: number) => full(x, y1) && (stands(y) || !stands(y1));
    const c = x % COLS, r = hash(x, y), up = above(y - 1), down = full(x, y + 1), alt = second.some(b => inside(b, i, y));
    // Fade to near black away from open air, so the eye stays on the play space.
    let deep = 3;
    for (let d = 1; d < 3 && deep === 3; d++) if (!full(x - d, y) || !full(x + d, y) || !above(y - d) || !full(x, y + d)) deep = d;
    const row = alt ? (up ? ROW.fill2 : ROW.top2) : up ? (down ? ROW.fill : ROW.under) : ROW.top;
    const col = plain && row === ROW.fill && deep > 1 ? plain[Math.floor(hash(y, x) * plain.length)] : c;
    t.ground.putTileAt(row * COLS + col, i, y - top)!.tint = [0, 0xffffff, 0x959ca2, 0x555b61][deep];
    if (up && down && deep < 3 && r < 0.2 && !alt) put(t.decals, ROW.decals, Math.floor(r / 0.2 * COLS));
    if (!full(x - 1, y)) put(t.left, ROW.edges, 0);
    if (!full(x + 1, y)) put(t.right, ROW.edges, 1);
    if (!up && r < plants && !hidden.some(b => inside(b, i, y - 1))) put(r < 0.16 ? t.front : t.back, ROW.edges, 2 + Math.floor(hash(y, x) * 6), -1);
    if (!down && r < 0.7) put(t.back, ROW.hanging, c, 1);
  }

  private water([x, y, w, h]: Box) {
    const { s } = this;
    if (!s.anims.exists('water')) s.anims.create({ key: 'water', frames: s.anims.generateFrameNumbers('water', {}), frameRate: 5, repeat: -1 });
    if (h > 2) s.add.rectangle(x * TILE, y * TILE + 60, w * TILE, h * TILE - 60, 0x0d2529).setOrigin(0).setDepth(3);
    for (let i = 0; i < w; i++) s.add.sprite((x + i) * TILE, y * TILE - 2, 'water').setOrigin(0).setAlpha(0.92).setDepth(3).play('water');
  }

  private prop(a: Placed, [name, x, floor, how = {}]: Prop) {
    const img = addProp(this.s, name, (x + a.x) * TILE, floor * TILE);
    if (how.hang) img.setOrigin(0.5, 0); else img.setOrigin(0.5, 1).setY(floor * TILE + (img.texture.key === 'metro-props' ? 0 : 1)); // later sheets have an outline under each prop
    img.setFlipX(!!how.flip).setDepth(how.depth ?? 0.5);
    if (how.flicker) this.flickering.push({ img, on: name, off: how.flicker });
    if (how.sham) this.shams.push({ area: a.id, img, name, peep: how.peep ?? name });
  }

  private light(kind: 'warm' | 'cold', x: number, y: number, tall = 1) {
    const cone = addProp(this.s, kind, x, y).setOrigin(0.5, 0).setScale(1, tall).setDepth(2.6).setBlendMode(Phaser.BlendModes.ADD);
    if (kind === 'warm') this.s.tweens.add({ targets: cone, alpha: 0.86, duration: 1300 + clamp(x % 1000, 0, 900), yoyo: true, repeat: -1, ease: 'Stepped', easeParams: [3] });
  }
}
