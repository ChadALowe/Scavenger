import { wake } from './sfx';
import { POCKET } from './view';

const ACTIONS = ['left', 'right', 'down', 'jump', 'attack', 'shoot', 'dodge', 'use', 'swap', 'bomb'] as const;
export type Action = typeof ACTIONS[number];
const KEYS: Record<string, Action> = {
  KeyA: 'left', ArrowLeft: 'left', KeyD: 'right', ArrowRight: 'right', KeyS: 'down', ArrowDown: 'down',
  Space: 'jump', KeyW: 'jump', ArrowUp: 'jump', KeyZ: 'jump',
  KeyJ: 'attack', KeyX: 'attack', Mouse0: 'attack',
  KeyK: 'shoot', KeyC: 'shoot', Mouse2: 'shoot',
  KeyL: 'dodge', ShiftLeft: 'dodge', ShiftRight: 'dodge',
  KeyE: 'use', Enter: 'use', KeyQ: 'swap', KeyG: 'bomb', Mouse1: 'bomb', // and the wheel swaps
};
const PAD: Record<number, Action> = {
  0: 'jump', 1: 'dodge', 2: 'attack', 3: 'shoot', 4: 'swap', 5: 'dodge', 6: 'bomb', 7: 'shoot', 12: 'use', 13: 'down', 14: 'left', 15: 'right',
};
export type MenuKey = 'up' | 'down' | 'left' | 'right' | 'ok' | 'back' | 'click' | 'pause';
const MENU: Record<string, MenuKey> = {
  ArrowUp: 'up', KeyW: 'up', ArrowDown: 'down', KeyS: 'down', ArrowLeft: 'left', KeyA: 'left', ArrowRight: 'right', KeyD: 'right',
  Enter: 'ok', Space: 'ok', KeyJ: 'ok', KeyX: 'ok', KeyE: 'ok', Escape: 'pause', KeyP: 'pause', Backspace: 'back', KeyL: 'back',
};
/** These go on moving the cursor while a key is held. Anything else counts once, so nothing is bought or erased by accident. */
const REPEATS: readonly MenuKey[] = ['up', 'down', 'left', 'right'];
const PAD_MENU: Record<number, MenuKey> = { 0: 'ok', 1: 'back', 9: 'pause', 12: 'up', 13: 'down', 14: 'left', 15: 'right' };
/** Letting go of Jump cuts it short. Taps on glass are quick, and some arrive only when they are over, so there it lasts at least this many ms. */
const HOP = 140;
const flags = () => Object.fromEntries(ACTIONS.map(a => [a, false])) as Record<Action, boolean>;

/** What the player used last. It decides which buttons the texts name, and whether the on-screen ones show. */
export type Means = 'keys' | 'pad' | 'touch';

/** Keyboard, mouse, gamepad and fingers merged into held states plus a "pressed recently" age for buffering. */
class Controls {
  held = flags();
  /** Extra held actions injected by automated playtests. */
  virtual = new Set<Action>();
  /** Held on the on-screen controls: see touch.ts. */
  readonly touched = new Set<Action>();
  private down = new Set<string>();
  private tapped = new Set<Action>();
  /** Menu buttons pressed since the menu last looked. */
  menu: MenuKey[] = [];
  /** Where the mouse is on the picture, in game pixels. `moved` since the last frame. */
  mouse = { x: -1, y: -1, moved: false };
  private nudged = false;
  by: Means = POCKET ? 'touch' : 'keys';
  private padMenu = new Set<MenuKey>(); // held on any gamepad
  private padBusy = false;
  private hop = 0; // ms left of a jump that goes on although the thumb may be gone
  private age = Object.fromEntries(ACTIONS.map(a => [a, Infinity])) as Record<Action, number>;

  constructor() {
    const press = (code: string) => {
      const a = KEYS[code];
      if (a && !this.down.has(code)) this.tapped.add(a);
      this.down.add(code);
    };
    addEventListener('keydown', e => {
      if (e.ctrlKey || e.metaKey || e.altKey) return;
      if (e.code in KEYS) e.preventDefault();
      this.by = 'keys';
      if (!e.repeat) press(e.code);
      const key = MENU[e.code];
      if (key && (!e.repeat || REPEATS.includes(key))) this.menu.push(key);
    });
    addEventListener('keyup', e => this.down.delete(e.code));
    addEventListener('mousedown', e => {
      if ((e.target as Element).tagName !== 'CANVAS') return;
      this.by = 'keys';
      if (e.button === 1) e.preventDefault(); // or the browser starts to scroll
      press('Mouse' + e.button);
      if (e.button === 0) this.menu.push('click');
    });
    addEventListener('mousemove', e => {
      const c = e.target as HTMLCanvasElement;
      if (c.tagName === 'CANVAS') this.point(e.clientX, e.clientY, c);
    });
    addEventListener('mouseup', e => this.down.delete('Mouse' + e.button));
    let rolled = -Infinity; // one turn of the wheel is many events
    addEventListener('wheel', e => {
      if ((e.target as Element).tagName === 'CANVAS' && e.timeStamp - rolled > 200) this.tap('swap');
      rolled = e.timeStamp;
    }, { passive: true });
    addEventListener('contextmenu', e => { if ((e.target as Element).tagName === 'CANVAS') e.preventDefault(); });
    addEventListener('blur', () => this.down.clear());
  }

  /** Move the mouse, or a finger in a menu, to a place on the page. */
  point(x: number, y: number, c: HTMLCanvasElement) {
    const r = c.getBoundingClientRect();
    this.mouse.x = (x - r.left) * c.width / r.width; this.mouse.y = (y - r.top) * c.height / r.height;
    this.nudged = true;
  }
  /** Press a button for a moment. */
  tap(a: Action) { this.tapped.add(a); }
  /** The text that fits what the player holds. */
  say(keys: string, pad: string, touch: string) { return { keys, pad, touch }[this.by]; }

  poll() {
    const now = flags();
    this.mouse.moved = this.nudged; this.nudged = false;
    for (const code of this.down) if (KEYS[code]) now[KEYS[code]] = true;
    for (const a of [...this.virtual, ...this.touched]) now[a] = true;
    const menu = new Set<MenuKey>();
    let busy = false;
    for (const pad of navigator.getGamepads?.() ?? []) {
      if (!pad) continue;
      pad.buttons.forEach((b, i) => { if (b.pressed) { busy = true; if (PAD[i]) now[PAD[i]] = true; if (PAD_MENU[i]) menu.add(PAD_MENU[i]); } });
      const [x = 0, y = 0] = pad.axes;
      if (x < -0.35) now.left = true;
      if (x > 0.35) now.right = true;
      if (y > 0.6) now.down = true;
      if (Math.max(Math.abs(x), Math.abs(y)) > 0.6) { busy = true; menu.add(Math.abs(x) >= Math.abs(y) ? (x < 0 ? 'left' : 'right') : y < 0 ? 'up' : 'down'); }
    }
    for (const k of menu) if (!this.padMenu.has(k)) this.menu.push(k);
    if (busy && !this.padBusy && !this.touched.size) { this.by = 'pad'; wake(); } // some phones report gamepads that are not there
    this.padMenu = menu; this.padBusy = busy;
    for (const a of ACTIONS) if ((now[a] && !this.held[a]) || this.tapped.has(a)) this.age[a] = 0;
    this.tapped.clear();
    this.held = now;
  }
  tick(dt: number) {
    for (const a of ACTIONS) this.age[a] += dt;
    if ((this.hop -= dt) > 0) this.held.jump = true;
  }
  /** True once if the action was pressed within the window. Thumbs get more time, above all while they stay on the button: glass gives no feel for the right moment. */
  take(a: Action, window: number) {
    if (this.by === 'touch') window = Math.max(window, this.touched.has(a) ? 400 : 180);
    if (this.age[a] > window) return false;
    this.age[a] = Infinity;
    if (a === 'jump' && this.by === 'touch') { this.hop = HOP; this.held.jump = true; }
    return true;
  }
  /** Whatever was pressed so far no longer counts. */
  forget() { for (const a of ACTIONS) this.age[a] = Infinity; this.hop = 0; }
  clear() { this.forget(); this.menu = []; }
  get axis() { return Number(this.held.right) - Number(this.held.left); }
}
export const controls = new Controls();
