// Screens that stop the game while they are open: the start, the pause menu, the volume and the results. The workbench is in shop.ts, the pictures of the story in tale.ts, and notes in cards.ts.
import type { GameScene } from './scene';
import { controls } from './controls';
import { List, Page, beside, type Item } from './menu';
import { INK } from './text';
import { LOUDEST, isBlocked, isMuted, level, setLevel, sfx, toggleMute, type Dial } from './sfx';
import type { TuneId } from './sound/tunes';
import { POCKET, VIEW } from './view';
import { noteCard } from './cards';
import { leaveTrial } from './trial';

export interface Screen {
  update(ms: number): void;
  destroy(): void;
  /** Music of its own. */
  tune?: TuneId;
  /** The music behind it is not muffled. */
  clear?: boolean;
}

export const clockText = (ms: number) => { const s = Math.floor(ms / 1000); return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`; };

// --- full screen ---------------------------------------------------------------
/** iPhones have no full screen for web pages, and on iPads a swipe down ends it. There the game can be put on the home screen instead. */
const APPLE = POCKET && 'standalone' in navigator;
/** Opened from the home screen of a phone, with no browser around it. */
const INSTALLED = POCKET && (matchMedia('(display-mode: standalone), (display-mode: fullscreen)').matches || (navigator as { standalone?: boolean }).standalone === true);
export const CAN_FILL = document.fullscreenEnabled && !APPLE && !INSTALLED;
let wanted = true; // on a phone, unless the player has switched it off

export function fullScreen() {
  if (document.fullscreenElement) { void document.exitFullscreen(); return; }
  const { orientation } = screen as { orientation?: { lock?: (to: string) => Promise<void> } };
  document.documentElement.requestFullscreen({ navigationUI: 'hide' }).then(() => (POCKET ? orientation?.lock?.('landscape') : undefined)).catch(() => { /* not allowed in some embeds, and not every phone can lock its screen */ });
}
/** Playing goes on: on a phone that means on the whole screen. */
function play(s: GameScene) { s.close(); if (POCKET && CAN_FILL && wanted && !document.fullscreenElement) fullScreen(); }

// --- screens -------------------------------------------------------------------
/** Browsers allow sound and full screen only after a tap or a key, so a phone always starts with this, and a computer when there is a story to tell. */
export function startScreen(s: GameScene): Screen {
  const page = new Page(s), mid = VIEW.w / 2;
  page.shade(0.6);
  page.text(mid, 88, 'Scavenger', INK.bright, 'title').setOrigin(0.5, 0).setScale(3);
  const tap = page.text(mid, 196, controls.say('Press Enter to play', 'Press A to play', 'Tap to play'), INK.gold, 'title').setOrigin(0.5, 0);
  if (APPLE && !INSTALLED) page.text(mid, VIEW.h - 52, 'For full screen: tap Share, then Add to Home Screen', INK.plain).setOrigin(0.5, 0);
  let t = 0;
  return {
    clear: true,
    update(ms) {
      tap.setAlpha((t += ms) % 1300 < 900 ? 1 : 0.4);
      if (controls.menu.some(k => k === 'ok' || k === 'click' || k === 'pause')) { play(s); if (s.isNew) s.prologue(); }
    },
    destroy() { page.destroy(); },
  };
}

const built = (id: string) => (s: GameScene) => !!s.save.upgrades[id];
/** What it does, the keys, the gamepad button, how with thumbs where that is not plain to see, and whether it is there yet. */
const KEYS: [what: string, keys: string, pad: string, touch: string, there?: (s: GameScene) => boolean][] = [
  ['Move', 'A D or arrows', 'Stick', 'Slide your left thumb'], ['Jump', 'Space or W', 'A', 'Hold to go higher'], ['Attack', 'J or X', 'X', 'Hold to keep swinging'], ['Shoot', 'K or C', 'Y', ''], ['Dodge', 'L or Shift', 'B', ''],
  ['Drop down', 'S on a ledge', 'Down', 'Pull the stick down'], ['Workbench', 'E at a camp', 'Up', 'Tools, at a camp'], ['Field kit', 'E', 'Up', 'Shows when you are hurt', built('kit')],
  ['Weapons', 'Q or mouse wheel', 'LB', 'Small button by Attack', s => s.owns('hammer') || s.owns('shotgun')], ['Firebomb', 'G or middle click', 'LT', 'Small button by Shoot', s => s.owns('bombs')],
  ['Plunge', 'S and J in the air', 'Down and X', 'In the air: stick down, Attack', built('plunge')], ['Breach round', 'Hold K', 'Hold Y', 'Hold Shoot', built('breach')],
];
const SURE = () => controls.say('Erase progress? Press again', 'Erase progress? Press again', 'Erase all? Tap again');

const again = (s: GameScene): Item => (s.practice ? { text: 'Leave practice', act: leaveTrial } : { text: 'New game', sure: SURE(), act: () => { play(s); s.restart(); } });

export function pauseScreen(s: GameScene): Screen {
  const page = new Page(s), touch = controls.by === 'touch', keys = KEYS.filter(([, , , thumb, there]) => (!there || there(s)) && (!touch || thumb));
  const w = touch ? 572 : 452, h = touch ? 296 : 84 + Math.max(10, keys.length) * 16, x = (VIEW.w - w) / 2, y = (VIEW.h - h) / 2;
  page.shade(0.6);
  page.plate('panel', x, y, w, h);
  page.text(VIEW.w / 2, y + 16, 'Paused', INK.bright, 'title').setOrigin(0.5, 0);
  const full: Item = { text: 'Full screen', value: () => (document.fullscreenElement ? 'on' : 'off'), act: () => { wanted = !document.fullscreenElement; fullScreen(); } };
  const list = new List(page, [
    { text: 'Resume', act: () => play(s) },
    { text: 'Back to the last camp', act: () => { play(s); s.retry(); } },
    { text: 'Sound', value: () => (isMuted() ? 'off' : isBlocked() ? controls.say('press a key', 'press a key', 'tap') : 'on'), act: () => s.show(soundScreen) },
    ...(CAN_FILL ? [full] : []),
    ...(s.read.length ? [{ text: 'Notes', value: () => `${s.read.length} of ${s.found.allNotes}`, act: () => s.show(noteCard(s.read, pauseScreen)) }] : []),
    again(s),
  ], x + 22, y + 52, touch ? 266 : 168, touch ? 35 : 18);
  const kx = x + (touch ? 322 : 232), gap = touch ? 20 : 16;
  keys.forEach(([what, key, pad, thumb], i) => { page.text(kx, y + 50 + i * gap, what, INK.dim); page.text(kx + 80, y + 50 + i * gap, controls.say(key, pad, thumb)); });
  const { found } = s, line = [`Time ${clockText(s.save.ms)}`, `Deaths ${s.save.deaths}`, `Scrap finds ${found.got}/${found.all}`, `Secrets ${found.secrets}/${found.allSecrets}`];
  page.text(VIEW.w / 2, y + h - 30, line.join('     '), INK.good).setOrigin(0.5, 0);
  return {
    update() { if (controls.menu.some(k => k === 'back' || k === 'pause') || (touch && beside(x, y, w, h))) play(s); else list.update(); },
    destroy() { page.destroy(); },
  };
}

/** How loud the music and the effects are. Both can be heard while they are changed. */
export function soundScreen(s: GameScene): Screen {
  const page = new Page(s), touch = controls.by === 'touch', w = touch ? 432 : 316, h = touch ? 244 : 156, x = (VIEW.w - w) / 2, y = (VIEW.h - h) / 2;
  const step = touch ? 44 : 22, left = x + 22, top = y + (touch ? 56 : 50), at = touch ? 126 : 82, size = touch ? 46 : 18, gap = touch ? 11 : 9; // `at`: where the first button starts
  page.shade(0.6);
  page.plate('panel', x, y, w, h);
  page.text(VIEW.w / 2, y + 16, 'Sound', INK.bright, 'title').setOrigin(0.5, 0);
  const set = (what: Dial, to: number) => { setLevel(what, to); sfx(what === 'effects' ? 'crate' : 'pick'); };
  const item = (what: Dial, text: string): Item => ({
    text, value: () => (isMuted() ? '-' : String(level(what))), turn: by => set(what, level(what) + by), act: () => set(what, (level(what) + 1) % (LOUDEST + 1)),
  });
  const leave = () => s.show(pauseScreen);
  const list = new List(page, [item('music', 'Music'), item('effects', 'Effects'), { text: 'Sound', value: () => (isMuted() ? 'off' : 'on'), act: toggleMute, turn: toggleMute }, { text: 'Back', act: leave }], left, top, w - 44, step);
  // On the first two lines: less, ten bars, more.
  const block = (bx: number, by: number, bw: number, bh: number, color = 0x0b0d10) => page.keep(s.add.rectangle(bx, by, bw, bh, color).setOrigin(0).setScrollFactor(0).setDepth(23));
  const less = left + at, bars = less + size + 8, more = bars + LOUDEST * gap + 5;
  const dials = (['music', 'effects'] as const).map((what, i) => {
    const mid = top + i * step + (touch ? 8 : 5), long = touch ? 14 : 8, thick = touch ? 4 : 2;
    for (const bx of [less, more]) {
      page.plate('slot', bx, mid - (touch ? 17 : 9), size, touch ? 34 : 18, 5).setDepth(22.5);
      block(bx + (size - long) / 2, mid - thick / 2, long, thick, INK.plain);
    }
    block(more + (size - thick) / 2, mid - long / 2, thick, long, INK.plain);
    return { what, mid, lit: Array.from({ length: LOUDEST }, (_, k) => { const tall = (touch ? 6 : 4) + k * (touch ? 2 : 1), y = mid + (touch ? 12 : 7) - tall; block(bars + k * gap - 1, y - 1, gap - 1, tall + 2); return block(bars + k * gap, y, gap - 3, tall); }) };
  });
  /** Which of these was tapped, if it was one of them. */
  const tapped = () => {
    const { x: mx, y: my } = controls.mouse, dial = dials.find(d => Math.abs(my - d.mid) <= step / 2);
    if (!dial || mx < less - 6 || mx > more + size + 6) return false;
    set(dial.what, mx < bars - 4 ? level(dial.what) - 1 : mx > more - 3 ? level(dial.what) + 1 : Math.floor((mx - bars) / gap) + 1);
    return true;
  };
  const draw = () => { for (const { what, lit } of dials) lit.forEach((b, k) => b.setFillStyle(k >= level(what) ? 0x2a3137 : isMuted() ? 0x5c676b : INK.gold)); };
  draw();
  return {
    clear: true,
    update() {
      const { menu } = controls;
      if (menu.some(k => k === 'back' || k === 'pause') || (touch && beside(x, y, w, h))) { leave(); return; }
      if (menu.includes('click') && tapped()) controls.menu = menu.filter(k => k !== 'click');
      draw();
      list.update(); // last, because it may close this screen
    },
    destroy() { page.destroy(); },
  };
}

export function resultsScreen(s: GameScene): Screen {
  const page = new Page(s), touch = controls.by === 'touch', w = touch ? 372 : 320, h = touch ? 272 : 252, x = (VIEW.w - w) / 2, y = touch ? 44 : 54, { found } = s;
  page.shade(0.55);
  page.plate('panel', x, y, w, h);
  page.text(VIEW.w / 2, y + 20, 'The lamps are on', INK.bright, 'title').setOrigin(0.5, 0);
  page.text(VIEW.w / 2, y + 42, 'The pump is home, and Line 4 is dry.').setOrigin(0.5, 0);
  const rows = [['Time', clockText(s.save.ms)], ['Deaths', String(s.save.deaths)], ['Scrap finds', `${found.got} of ${found.all}`], ['Secrets', `${found.secrets} of ${found.allSecrets}`], ['Notes', `${found.notes} of ${found.allNotes}`]];
  rows.forEach(([a, b], i) => { page.text(x + 70, y + 68 + i * 18, a, INK.dim); page.text(x + w - 70, y + 68 + i * 18, b, INK.gold).setOrigin(1, 0); });
  if (found.notes < found.allNotes) page.text(VIEW.w / 2, y + 161, `Read all ${found.allNotes} notes in one game to see who comes across the bay`, INK.dim).setOrigin(0.5, 0);
  // The choices only come once the player has stopped pressing buttons, or the last swings of the fight would choose for them.
  let list: List | null = null, wait = 900;
  return {
    tune: 'end',
    update(ms) {
      if (!list) {
        if (controls.menu.some(k => k === 'ok' || k === 'click')) wait = Math.max(wait, 500);
        if ((wait -= ms) > 0) { controls.menu.length = 0; return; }
      }
      list ??= new List(page, [
        { text: 'Keep exploring', act: () => { play(s); s.retry(); } },
        again(s),
      ], x + (touch ? 46 : 64), y + h - (touch ? 90 : 72), touch ? 280 : 190, touch ? 38 : 20);
      list.update();
    },
    destroy() { page.destroy(); },
  };
}
