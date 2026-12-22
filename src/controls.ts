const ACTIONS = ['left', 'right', 'down', 'jump', 'attack', 'shoot', 'dodge', 'use'] as const;
export type Action = typeof ACTIONS[number];
const KEYS: Record<string, Action> = {
  KeyA: 'left', ArrowLeft: 'left', KeyD: 'right', ArrowRight: 'right', KeyS: 'down', ArrowDown: 'down',
  Space: 'jump', KeyW: 'jump', ArrowUp: 'jump', KeyZ: 'jump',
  KeyJ: 'attack', KeyX: 'attack', Mouse0: 'attack',
  KeyK: 'shoot', KeyC: 'shoot', Mouse2: 'shoot',
  KeyL: 'dodge', ShiftLeft: 'dodge', ShiftRight: 'dodge',
  KeyE: 'use', Enter: 'use',
};
const PAD: Record<number, Action> = {
  0: 'jump', 1: 'dodge', 2: 'attack', 3: 'shoot', 5: 'dodge', 7: 'shoot', 12: 'use', 13: 'down', 14: 'left', 15: 'right',
};
export type MenuKey = 'up' | 'down' | 'left' | 'right' | 'ok' | 'back' | 'click' | 'pause';
const MENU: Record<string, MenuKey> = {
  ArrowUp: 'up', KeyW: 'up', ArrowDown: 'down', KeyS: 'down', ArrowLeft: 'left', KeyA: 'left', ArrowRight: 'right', KeyD: 'right',
  Enter: 'ok', Space: 'ok', KeyJ: 'ok', KeyX: 'ok', KeyE: 'ok', Escape: 'pause', KeyP: 'pause', Backspace: 'back', KeyL: 'back',
};
const PAD_MENU: Record<number, MenuKey> = { 0: 'ok', 1: 'back', 9: 'pause', 12: 'up', 13: 'down', 14: 'left', 15: 'right' };
const flags = () => Object.fromEntries(ACTIONS.map(a => [a, false])) as Record<Action, boolean>;

/** Keyboard, mouse and gamepad merged into held states plus a "pressed recently" age for buffering. */
class Controls {
  held = flags();
  /** Extra held actions injected by automated playtests. */
  virtual = new Set<Action>();
  private down = new Set<string>();
  private tapped = new Set<Action>();
  /** Menu buttons pressed since the menu last looked. */
  menu: MenuKey[] = [];
  /** Where the mouse is on the picture, in game pixels. `moved` since the last frame. */
  mouse = { x: -1, y: -1, moved: false };
  private nudged = false;
  /** Whether the last button came from a gamepad, so hints can name the right one. */
  pad = false;
  private padDown = new Set<number>();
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
      this.pad = false;
      if (!e.repeat) press(e.code);
      if (MENU[e.code]) this.menu.push(MENU[e.code]);
    });
    addEventListener('keyup', e => this.down.delete(e.code));
    addEventListener('mousedown', e => {
      if ((e.target as Element).tagName !== 'CANVAS') return;
      this.pad = false;
      press('Mouse' + e.button);
      if (e.button === 0) this.menu.push('click');
    });
    addEventListener('mousemove', e => {
      const c = e.target as HTMLCanvasElement;
      if (c.tagName !== 'CANVAS') return;
      const r = c.getBoundingClientRect();
      this.mouse.x = (e.clientX - r.left) * c.width / r.width; this.mouse.y = (e.clientY - r.top) * c.height / r.height;
      this.nudged = true;
    });
    addEventListener('mouseup', e => this.down.delete('Mouse' + e.button));
    addEventListener('contextmenu', e => { if ((e.target as Element).tagName === 'CANVAS') e.preventDefault(); });
    addEventListener('blur', () => this.down.clear());
  }

  poll() {
    const now = flags();
    this.mouse.moved = this.nudged; this.nudged = false;
    for (const code of this.down) if (KEYS[code]) now[KEYS[code]] = true;
    for (const a of this.virtual) now[a] = true;
    for (const pad of navigator.getGamepads?.() ?? []) {
      if (!pad) continue;
      for (const [i, a] of Object.entries(PAD)) if (pad.buttons[Number(i)]?.pressed) now[a] = true;
      for (const i of Object.keys(PAD_MENU).map(Number)) {
        const on = !!pad.buttons[i]?.pressed;
        if (on && !this.padDown.has(i)) { this.menu.push(PAD_MENU[i]); this.pad = true; }
        if (on) this.padDown.add(i); else this.padDown.delete(i);
      }
      if (pad.axes[0] < -0.35) now.left = true;
      if (pad.axes[0] > 0.35) now.right = true;
      if (pad.axes[1] > 0.6) now.down = true;
    }
    for (const a of ACTIONS) if ((now[a] && !this.held[a]) || this.tapped.has(a)) this.age[a] = 0;
    this.tapped.clear();
    this.held = now;
  }
  tick(dt: number) { for (const a of ACTIONS) this.age[a] += dt; }
  /** True once if the action was pressed within the window. */
  take(a: Action, window: number) {
    if (this.age[a] > window) return false;
    this.age[a] = Infinity;
    return true;
  }
  clear() { for (const a of ACTIONS) this.age[a] = Infinity; this.menu = []; }
  get axis() { return Number(this.held.right) - Number(this.held.left); }
}
export const controls = new Controls();
