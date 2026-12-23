// Draws the level's moving parts: lifts, crumbling floors, steam, crates, scrap, cracked walls and shutters.
import type Phaser from 'phaser';
import { Crumble, type Lift } from './body';
import { TILE, type Box } from './geom';
import { CRACKED_HITS, type World } from './world';
import { AREAS, gather } from './level';
import { addProp, tilePiece } from './scenery';

type Img = Phaser.GameObjects.Image;

export class Fixtures {
  private readonly group: Phaser.GameObjects.Group;
  private readonly lifts: { lift: Lift; img: Img; rope: Img[]; top: number }[] = [];
  private readonly crumbles: { c: Crumble; parts: { img: Img; dx: number }[] }[] = [];
  private readonly jets: { nozzle: Img; plume: Phaser.GameObjects.Image }[] = [];
  private readonly crates: Img[];
  private readonly loot: Img[];
  private readonly gear: { img: Img; glint: Img }[];
  private readonly cracks: Img[][];
  private shutters: { img: Img; to: number; t: number; opening: boolean }[] = [];

  constructor(private s: Phaser.Scene, private world: World) {
    this.group = s.add.group();
    const add = <T extends Phaser.GameObjects.GameObject>(o: T) => { this.group.add(o); return o; };
    const areaOf = (x: number) => AREAS.find(a => x / TILE < a.x + a.w) ?? AREAS[AREAS.length - 1];

    const lifts = gather(a => a.lifts, l => l), crumbles = gather(a => a.crumbles, c => c);
    world.lifts.forEach((lift, i) => {
      const { look, rail = 'rail', rope } = lifts[i];
      // The rail it runs on, so you can see where it is going.
      const len = Math.hypot(lift.bx - lift.ax, lift.by - lift.ay);
      const angle = Math.atan2(lift.by - lift.ay, lift.bx - lift.ax);
      if (rail) for (let d = 0; d < len; d += 32) {
        const piece = add(addProp(s, rail, lift.ax + lift.w / 2 + Math.cos(angle) * d, lift.ay + 17 + Math.sin(angle) * d).setOrigin(0.5, 0).setDepth(0.6).setAngle(angle * 180 / Math.PI - 90));
        if (len - d < 32) piece.setCrop(0, 0, 8, Math.ceil(len - d));
      }
      const top = rope ? rope[1] * TILE : 0, lines: Img[] = [];
      if (rope) for (let y = Math.max(lift.ay, lift.by); y > top; y -= lines[0].height) lines.push(add(addProp(s, rope[0], 0, 0).setOrigin(0.5, 1).setDepth(1.24)));
      this.lifts.push({ lift, top, rope: lines, img: add(addProp(s, look ?? `lift${Math.round(lift.w / TILE)}`, 0, 0).setOrigin(0.5, 0).setDepth(1.25)) });
    });
    world.crumbles.forEach((c, i) => {
      const n = Math.round(c.w / TILE), { tiles } = areaOf(c.x).look, look = crumbles[i][3];
      const piece = (k: number) => ({ dx: k * TILE, img: add(tilePiece(s, tiles, 9, k === 0 ? 0 : k === n - 1 ? 7 : 1 + (k % 6)).setOrigin(0).setDepth(1.25)) });
      this.crumbles.push({ c, parts: look ? [{ dx: c.w / 2, img: add(addProp(s, look, 0, 0).setOrigin(0.5, 0).setDepth(1.25)) }] : Array.from({ length: n }, (_, k) => piece(k)) });
    });
    for (const j of world.jets) {
      const angle = { up: 0, right: 90, down: 180, left: -90 }[j.from === 'down' ? 'up' : j.from === 'up' ? 'down' : j.from === 'left' ? 'right' : 'left'];
      const x = j.from === 'left' ? j.x : j.from === 'right' ? j.x + j.w : j.x + j.w / 2, y = j.from === 'up' ? j.y : j.from === 'down' ? j.y + j.h : j.y + j.h / 2;
      const reach = j.from === 'left' || j.from === 'right' ? j.w : j.h;
      this.jets.push({
        nozzle: add(addProp(s, j.kind === 'arc' ? 'coil' : 'nozzle', x, y).setOrigin(0.5, 1).setAngle(angle).setDepth(1.3)),
        plume: add(addProp(s, `${j.kind}0`, x, y).setOrigin(0.5, 1).setAngle(angle).setDepth(2.7).setScale(1, reach / 96)),
      });
    }
    this.crates = world.crates.map((c, i) => { const looks = areaOf(c.x).look.crates ?? ['cache0', 'cache1']; return add(addProp(s, looks[i % looks.length], c.x, c.y).setOrigin(0.5, 1).setDepth(1.5)); });
    this.loot = world.loot.map(l => add(addProp(s, l.amount >= 20 ? 'strongbox' : l.amount >= 5 ? 'bundle' : 'bit0', l.x, l.y).setOrigin(0.5, 1).setDepth(1.55)));
    this.gear = world.gear.map(g => ({ img: add(addProp(s, `gear-${g.id}`, g.x, g.y + 1).setOrigin(0.5, 1).setDepth(1.54)), glint: add(addProp(s, 'glint0', g.x, g.y - 20).setDepth(1.56)) }));
    this.cracks = world.cracked.map(c => {
      const out: Img[] = [];
      for (let y = 0; y < c.box[3]; y++) for (let x = 0; x < c.box[2]; x++) out.push(add(addProp(s, `crack0${'abc'[(x * 2 + y) % 3]}`, (c.box[0] + x) * TILE, (c.box[1] + y) * TILE).setOrigin(0).setDepth(1.3)));
      return out;
    });
  }

  /** Bring down the shutters of a fight, or raise them again. */
  shut(boxes: Box[]) {
    for (const [x, y, w, h] of boxes) for (let i = h; i > 0; i -= 2) {
      const img = addProp(this.s, 'shutter', x * TILE, 0).setOrigin(0).setDepth(1.1).setDisplaySize(w * TILE, 2 * TILE);
      this.group.add(img);
      this.shutters.push({ img, to: (y + i - 2) * TILE, t: 0, opening: false });
    }
  }
  open() { for (const s of this.shutters) { s.opening = true; s.t = 0; } }

  /** `dt` is the game time that passed since the last picture. */
  draw(dt: number) {
    const { world } = this, clock = world.clock;
    for (const { lift, img, rope, top } of this.lifts) {
      const x = Math.round(lift.x + lift.w / 2), y = Math.round(lift.y);
      img.setPosition(x, y);
      rope.forEach((r, i) => { // cut off at the top
        const end = y - i * r.height, over = Math.max(0, top - (end - r.height));
        r.setPosition(x, end).setVisible(over < r.height).setCrop(0, over, r.width, r.height - over);
      });
    }
    for (const { c, parts } of this.crumbles) {
      const falling = c.t - Crumble.HOLD, back = c.t - Crumble.HOLD - Crumble.GONE + 350;
      const shake = c.t >= 0 && falling < 0 ? Math.round(Math.sin(c.t / 16)) : 0;
      parts.forEach(({ img, dx }, i) => {
        const drop = falling > 0 && back < 0 ? falling * falling * (0.0004 + i % 3 * 0.00012) : 0;
        img.setPosition(c.x + dx + shake * (i % 2 ? 1 : -1), c.y + drop + (shake ? 1 : 0)).setAlpha(back > 0 ? Math.floor(back / 90) / 4 : falling > 0 ? Math.max(0, 1 - falling / 700) : 1);
      });
    }
    world.jets.forEach((j, i) => {
      const { plume } = this.jets[i], state = world.jet(j), frame = Math.floor(clock / 70) % 4;
      plume.setVisible(state > 0);
      if (state) plume.setFrame(state === 1 ? `${j.kind}-warn${frame % 2}` : `${j.kind}${frame}`);
    });
    world.crates.forEach((c, i) => this.crates[i].setVisible(!c.broken));
    world.loot.forEach((l, i) => this.loot[i].setVisible(!l.taken).setY(l.y - (l.amount >= 20 ? 0 : Math.round(2 + 2 * Math.sin(clock / 300 + i)))));
    world.gear.forEach((g, i) => { // a sparkle that wanders over it
      const { img, glint } = this.gear[i], n = Math.floor(clock / 640), t = clock % 640;
      img.setVisible(!g.taken);
      glint.setVisible(!g.taken && t < 360).setFrame(`glint${Math.min(3, Math.floor(t / 90))}`).setPosition(g.x + (n * 13) % 29 - 14, g.y - 8 - (n * 7) % 23);
    });
    world.cracked.forEach((c, i) => { for (const img of this.cracks[i]) img.setVisible(c.hits < CRACKED_HITS).setFrame(`crack${Math.min(c.hits, 2)}${img.frame.name.slice(-1)}`); });
    for (const s of this.shutters) {
      s.t += dt;
      const k = Math.min(1, s.t / (s.opening ? 500 : 160)), up = s.opening ? k * k : 1 - k * k;
      s.img.setY(s.to - up * 224).setAlpha(s.opening ? 1 - k : 1);
      if (s.opening && k === 1) s.img.destroy();
    }
    this.shutters = this.shutters.filter(s => s.img.active);
  }
  destroy() { this.group.destroy(true); }
}
