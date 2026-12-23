// The on-screen controls for phones and tablets: a stick that comes to the left thumb, and round buttons around the right one.
// They are page elements over the picture, so they stay sharp at any size and may lie beside it. Drawn in art/touch.aseprite.
import type { GameScene } from './scene';
import { controls, type Action } from './controls';
import { clamp } from './geom';
import { PRETEND } from './view';

export interface Safe { left: number; right: number; top: number; bottom: number }
interface Spot { x: number; y: number; r: number }
interface Cut { x: number; y: number; w: number; h: number }
/** A finger that steers: the middle of its stick, and where it pushes that, -1 to 1. */
interface Thumb { id: number; at: { x: number; y: number }; lean: { x: number; y: number } }
type Dir = 'left' | 'right' | 'down';

type Key = 'jump' | 'attack' | 'dodge' | 'shoot' | 'use' | 'swap' | 'bomb' | 'pause';
/** Width in px of the drawing, the round part, the name it shows in the first area, and the sides with nothing between it and the edge of the screen. */
const KEYS: Record<Key, { size: number; disc: string; name?: string; open?: ('right' | 'low' | 'top')[] }> = {
  jump: { size: 64, disc: 'big', name: 'Jump', open: ['right', 'low'] }, attack: { size: 64, disc: 'big', name: 'Attack', open: ['low'] },
  dodge: { size: 52, disc: 'mid', name: 'Dodge', open: ['right'] }, shoot: { size: 52, disc: 'mid', name: 'Shoot' },
  use: { size: 52, disc: 'mid' }, swap: { size: 44, disc: 'little', open: ['low'] }, bomb: { size: 44, disc: 'little' }, pause: { size: 32, disc: 'small', open: ['right', 'top'] },
};
type Part = Key | 'pad' | 'knob' | 'turn';
const ALL = Object.keys(KEYS) as Key[];
/** Those a thumb can slide onto from another one. */
const SLIDE: Key[] = ['jump', 'attack', 'dodge', 'shoot'];
const PAD = 92, KNOB = 40, REACH = 28; // px of the drawing. REACH is how far the knob moves
/**
 * Phones keep the outermost strips of the screen for swipes of their own (on Android 30 px, up to 50 if the player likes),
 * and some hold on to a touch that starts there until they know it is not one: a tap arrives late, or never.
 * So nothing to press lies within this many CSS px of the edges.
 */
export const EDGE = { side: 44, low: 20 };

/** What cameras, round corners and the bar at the bottom of the screen take up. */
export function safeArea(): Safe {
  const { paddingLeft, paddingRight, paddingTop, paddingBottom } = getComputedStyle(document.getElementById('safe')!);
  return { left: parseFloat(paddingLeft) || 0, right: parseFloat(paddingRight) || 0, top: parseFloat(paddingTop) || 0, bottom: parseFloat(paddingBottom) || 0 };
}

/** Where everything goes on a screen of w by h CSS px. `unit` is the size of one px of the drawings: always whole pixels of the screen, so they stay sharp. */
export function arrange(w: number, h: number, safe: Safe, ratio: number) {
  const unit = Math.max(1, Math.round(clamp(Math.min(h, w / 2) / 390, 0.9, 1.2) * ratio)) / ratio;
  const left = Math.max(safe.left, EDGE.side), right = w - Math.max(safe.right, EDGE.side), low = h - Math.max(safe.bottom, EDGE.low);
  const spot = (x: number, y: number, key: Key): Spot => ({ x: right - x * unit, y: low - y * unit, r: KEYS[key].size / 2 * unit });
  const keys: Record<Key, Spot> = {
    jump: spot(38, 36, 'jump'), attack: spot(110, 34, 'attack'), dodge: spot(34, 110, 'dodge'), shoot: spot(100, 104, 'shoot'), use: spot(66, 166, 'use'),
    swap: spot(168, 30, 'swap'), bomb: spot(155, 86, 'bomb'),
    pause: { x: right - 16 * unit, y: Math.max(safe.top, 10) + 16 * unit, r: 16 * unit },
  };
  return { unit, keys, stick: { x: left + 56 * unit, y: low - 50 * unit, r: PAD / 2 * unit } };
}

export class Touch {
  private readonly root = document.getElementById('touch')!;
  private readonly parts = new Map<Part, HTMLCanvasElement>();
  private readonly looks = new Map<Part, string>(); // what is drawn on each right now
  private readonly sheet: HTMLImageElement;
  private readonly cuts: Map<string, Cut>;
  private screen = ''; // the one everything is in place for
  private place!: ReturnType<typeof arrange>;
  /** What each finger on the screen is doing. `held` ones were down before a menu opened or the screen changed; `spent` ones do nothing until they are lifted. */
  private readonly fingers = new Map<number, Key | 'stick' | 'menu' | 'nothing' | 'held' | 'spent'>();
  private count = 0;             // fingers put down so far
  /** The newest has the stick. When it leaves, the one before goes on: it may only have been the ball of the thumb. */
  private thumbs: Thumb[] = [];
  private use = '';              // picture on the button that comes and goes
  private hidden = new Set<Key>(); // buttons that are of no use right now
  private held = 0;              // ms Attack has been held

  constructor(private s: GameScene) {
    this.sheet = s.textures.get('touch').getSourceImage() as HTMLImageElement;
    this.cuts = new Map((s.cache.json.get('touch').meta.slices as { name: string; keys: { bounds: Cut }[] }[]).map(({ name, keys }) => [name, keys[0].bounds]));
    const add = (part: Part, size: number) => {
      const el = document.createElement('canvas');
      el.width = el.height = size;
      this.root.append(el);
      this.parts.set(part, el);
    };
    add('pad', PAD); add('knob', KNOB);
    for (const k of ALL) add(k, KEYS[k].size);
    this.parts.set('turn', document.querySelector<HTMLCanvasElement>('#turn canvas')!);

    const listen = (type: 'pointerdown' | 'pointermove' | 'pointerup' | 'pointercancel', act: (e: PointerEvent) => void) =>
      addEventListener(type, e => { if (e.pointerType !== 'mouse' || PRETEND) act(e); });
    listen('pointerdown', e => this.down(e));
    listen('pointermove', e => this.move(e));
    listen('pointerup', e => this.up(e, true));
    listen('pointercancel', e => this.up(e, false));
    // The page must not scroll, zoom, show a magnifier or swipe back to the last page while thumbs are at work.
    addEventListener('touchstart', e => { if ((e.target as Element).closest('#game')) e.preventDefault(); }, { passive: false });
    // In case the browser forgets to tell that a finger has left.
    addEventListener('touchend', e => { const n = this.count; if (!e.touches.length) setTimeout(() => { if (n === this.count) this.release(); }, 80); });
    addEventListener('blur', () => this.release());
    document.addEventListener('visibilitychange', () => this.release());
    this.settle();
  }

  /** Put everything in its place. Called again whenever the screen may have changed. */
  settle() {
    const safe = safeArea(), ratio = devicePixelRatio || 1, screen = [innerWidth, innerHeight, ratio, ...Object.values(safe)].join();
    if (screen === this.screen) return;
    this.screen = screen;
    this.place = arrange(innerWidth, innerHeight, safe, ratio);
    const { unit, keys } = this.place;
    for (const [part, el] of this.parts) if (part !== 'turn') el.style.width = el.style.height = `${el.width * unit}px`;
    for (const k of ALL) this.put(k, keys[k].x, keys[k].y);
    this.park();
  }

  // --- fingers -----------------------------------------------------------------
  private down(e: PointerEvent) {
    if (!(e.target as Element).closest('#game')) return; // something else on the page
    e.preventDefault(); // or the browser would add a click of the mouse
    this.count++;
    this.thumbs = this.thumbs.filter(t => t.id !== e.pointerId);
    const known = controls.by === 'touch'; // or an open menu has yet to grow for thumbs
    controls.by = 'touch';
    const { clientX: x, clientY: y, pointerId: id } = e;
    if (this.s.screen) { this.fingers.set(id, known ? 'menu' : 'nothing'); controls.point(x, y, this.s.game.canvas); return; }
    const key = this.near(x, y, 1.35, ALL.filter(k => !this.hidden.has(k)));
    if (key) this.press(id, key);
    else if (x < innerWidth / 2) this.grab(id, x, y);
    else this.fingers.set(id, 'nothing');
    this.tell();
  }
  private move(e: PointerEvent) {
    const { clientX: x, clientY: y, pointerId: id } = e, hold = this.fingers.get(id);
    if (!hold || hold === 'spent') return;
    if (this.s.screen) { if (hold === 'menu') controls.point(x, y, this.s.game.canvas); return; }
    if (hold === 'menu' || hold === 'held') { // still down now that the game goes on: a left thumb steers again, from where it was, and a right one has to press anew
      if (this.thumbs.some(t => t.id === id)) { this.fingers.set(id, 'stick'); this.tilt(id, x, y); }
      else if (x < innerWidth / 2) this.grab(id, x, y); else this.fingers.set(id, 'spent');
    } else if (hold === 'stick') this.tilt(id, x, y);
    else if (hold === 'nothing' || SLIDE.includes(hold)) {
      // A thumb may slide from one button to the next, but has to leave the first clearly, so that a long press does not slip.
      const next = this.near(x, y, 0.85, SLIDE);
      if (next && next !== hold) this.press(id, next);
      else if (hold !== 'nothing' && !this.near(x, y, 1.8, [hold])) this.fingers.set(id, 'nothing');
    }
    this.tell();
  }
  private up(e: PointerEvent, done: boolean) {
    const hold = this.fingers.get(e.pointerId);
    if (!hold) return;
    this.fingers.delete(e.pointerId);
    this.thumbs = this.thumbs.filter(t => t.id !== e.pointerId);
    this.tell();
    if (hold === 'menu' && done) { controls.point(e.clientX, e.clientY, this.s.game.canvas); controls.menu.push('click'); }
  }
  release() { this.fingers.clear(); this.thumbs = []; this.tell(); }
  /** Fingers that are down stop pressing, but are not forgotten. */
  private park() {
    for (const [id, hold] of this.fingers) if (hold !== 'menu' && hold !== 'spent') this.fingers.set(id, 'held');
    this.tell();
  }

  /** The button under a finger. Fingers are thick, so up to `wide` times its size counts, and all of the way out to the edge of the screen. */
  private near(x: number, y: number, wide: number, keys: Key[]) {
    let best: Key | null = null;
    for (const k of keys) {
      const p = this.place.keys[k], { open = [] } = KEYS[k];
      let dx = x - p.x, dy = y - p.y;
      if (dx > 0 && open.includes('right')) dx = 0;
      if (dy > 0 && open.includes('low') || dy < 0 && open.includes('top')) dy = 0;
      const d = Math.hypot(dx, dy) / p.r;
      if (d < wide) { wide = d; best = k; }
    }
    return best;
  }
  private press(id: number, key: Key) {
    this.fingers.set(id, key);
    if (key === 'pause') controls.menu.push('pause'); else controls.tap(key);
  }
  /** The stick comes to wherever the thumb lands, unless that is on it already. */
  private grab(id: number, x: number, y: number) {
    this.fingers.set(id, 'stick');
    const { x: rx, y: ry, r } = this.place.stick;
    this.thumbs.push({ id, at: Math.hypot(x - rx, y - ry) < r * 1.2 ? { x: rx, y: ry } : { x: Math.max(x, r), y: clamp(y, r, innerHeight - r) }, lean: { x: 0, y: 0 } });
    this.tilt(id, x, y);
  }
  private tilt(id: number, x: number, y: number) {
    const { at, lean } = this.thumbs.find(t => t.id === id)!, reach = REACH * this.place.unit, dx = x - at.x, dy = y - at.y, over = Math.max(0, 1 - reach / (Math.hypot(dx, dy) || 1));
    at.x += dx * over; at.y += dy * over; // it follows, so turning round is quick however far the thumb has gone
    lean.x = (x - at.x) / reach; lean.y = (y - at.y) / reach;
  }
  /** The one that has the stick right now. */
  private get thumb() { return this.thumbs.filter(t => this.fingers.get(t.id) === 'stick').pop(); }
  /** Pass on what is held down. */
  private tell() {
    const { touched } = controls, { x, y } = this.thumb?.lean ?? { x: 0, y: 0 };
    touched.clear();
    if (Math.abs(x) > 0.3 && Math.abs(x) > Math.abs(y) * 0.4) touched.add(x < 0 ? 'left' : 'right');
    if (y > 0.6 && y > Math.abs(x) * 0.9) touched.add('down');
    for (const hold of this.fingers.values()) if (!['stick', 'menu', 'nothing', 'pause', 'held', 'spent'].includes(hold)) touched.add(hold as Action);
  }

  // --- drawing -----------------------------------------------------------------
  /** Called for every picture. */
  update(ms: number) {
    const { s } = this, p = s.player, on = controls.by === 'touch' && !s.screen && !s.photo;
    this.root.classList.toggle('on', on);
    this.draw('turn', [`turn${Math.min(2, Math.floor(performance.now() / 450) % 4)}`]);
    if (!on) { this.park(); return; }
    const holds = new Set(this.fingers.values());
    // Tapping fast on glass is tiring, so holding Attack goes on swinging.
    this.held = holds.has('attack') ? this.held + ms : 0;
    if (this.held > 250) controls.tap('attack');

    const use = s.bench ? 'i-bench' : s.note ? 'i-note' : p.kits > 0 && p.grounded && p.hp <= s.stats.maxHp - 2 ? 'i-kit' : '';
    if (use) this.use = use; // it keeps its picture while it fades away
    const shown: Partial<Record<Key, boolean>> = { use: !!use, swap: s.owns('hammer') || s.owns('shotgun'), bomb: s.owns('bombs') };
    this.hidden = new Set(ALL.filter(k => shown[k] === false));
    const looks: Partial<Record<Key, string>> = { use: this.use, attack: p.hammer ? 'i-hammer' : 'i-attack', shoot: p.shotgun ? 'i-shotgun' : 'i-shoot' };
    for (const k of ALL) {
      const { disc, name } = KEYS[k], down = holds.has(k);
      this.draw(k, [down ? `${disc}-on` : disc, looks[k] ?? `i-${k}`], s.save.camps.length ? '' : name, k === 'shoot' && !p.ammo || k === 'bomb' && !p.bombs, down);
      this.parts.get(k)!.classList.toggle('off', this.hidden.has(k));
      this.parts.get(k)!.classList.toggle('down', down);
    }
    const { thumb } = this, steer = !!thumb, { unit, stick } = this.place, { at, lean } = thumb ?? { at: stick, lean: { x: 0, y: 0 } }, far = 17 * unit; // the knob stays inside its ring
    this.draw('pad', [steer ? 'pad-on' : 'pad', ...(['left', 'right', 'down'] satisfies Dir[]).filter(d => steer && controls.touched.has(d)).map(d => `pad-${d}`)]);
    this.draw('knob', [steer ? 'knob-on' : 'knob']);
    this.put('pad', at.x, at.y); this.put('knob', at.x + lean.x * far, at.y + lean.y * far);
    for (const part of ['pad', 'knob'] as const) this.parts.get(part)!.classList.toggle('down', steer);
  }
  private put(part: Part, x: number, y: number) {
    const el = this.parts.get(part)!, ratio = devicePixelRatio || 1, snap = (v: number) => Math.round((v - el.width * this.place.unit / 2) * ratio) / ratio;
    el.style.transform = `translate(${snap(x)}px,${snap(y)}px)`;
  }
  /** Lay pictures from the sheet over each other, and a name under the last. Only when something has changed. */
  private draw(part: Part, pieces: string[], name = '', faint = false, down = false) {
    const look = [...pieces, name, faint].join();
    if (this.looks.get(part) === look) return;
    this.looks.set(part, look);
    const el = this.parts.get(part)!, g = el.getContext('2d')!, size = el.width;
    g.clearRect(0, 0, size, size);
    for (const piece of pieces) {
      const c = this.cuts.get(piece), icon = piece.startsWith('i-');
      if (!c) continue;
      g.globalAlpha = icon && faint ? 0.4 : 1;
      g.drawImage(this.sheet, c.x, c.y, c.w, c.h, (size - c.w) >> 1, ((size - c.h) >> 1) - (icon && name ? 5 : 0) + Number(icon && down), c.w, c.h);
    }
    g.globalAlpha = 1;
    if (name) this.write(g, name, size / 2, size / 2 + 9);
  }
  /** Text in the game's own letters, centred on x. */
  private write(g: CanvasRenderingContext2D, text: string, x: number, y: number) {
    const { chars } = this.s.cache.bitmapFont.get('font-text').data as { chars: Record<number, { x: number; y: number; width: number; height: number; xAdvance: number }> };
    const letters = [...text].map(c => chars[c.charCodeAt(0)]), image = this.s.textures.get('font-text').getSourceImage() as HTMLImageElement;
    let at = Math.round(x - letters.reduce((n, l) => n + l.xAdvance, 0) / 2) - 1;
    for (const l of letters) { g.drawImage(image, l.x, l.y, l.width, l.height, at, y, l.width, l.height); at += l.xAdvance; }
  }
}
