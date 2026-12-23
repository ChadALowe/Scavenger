// Screens that stop the game while they are open: the start on a phone, the pause menu and the results. The workbench is in shop.ts, the pictures of the story in tale.ts, and notes in cards.ts.
import type { GameScene } from './scene';
import { controls } from './controls';
import { List, Page, beside, type Item } from './menu';
import { INK } from './text';
import { isBlocked, isMuted, toggleMute } from './sfx';
import { POCKET, VIEW } from './view';
import { noteCard } from './cards';

export interface Screen { update(ms: number): void; destroy(): void }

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
/** Browsers allow full screen and sound only after a tap, so on a phone the game starts with one. */
export function startScreen(s: GameScene): Screen {
  const page = new Page(s), mid = VIEW.w / 2;
  page.shade(0.6);
  page.text(mid, 88, 'Scavenger', INK.bright, 'title').setOrigin(0.5, 0).setScale(3);
  const tap = page.text(mid, 196, controls.say('Press Enter to play', 'Press A to play', 'Tap to play'), INK.gold, 'title').setOrigin(0.5, 0);
  if (APPLE && !INSTALLED) page.text(mid, VIEW.h - 52, 'For full screen: tap Share, then Add to Home Screen', INK.plain).setOrigin(0.5, 0);
  let t = 0;
  return {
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
    { text: 'Sound', value: () => (isMuted() ? 'off' : isBlocked() ? controls.say('press a key', 'press a key', 'tap') : 'on'), act: () => { toggleMute(); } },
    ...(CAN_FILL ? [full] : []),
    ...(s.read.length ? [{ text: 'Notes', value: () => `${s.read.length} of ${s.found.allNotes}`, act: () => s.show(noteCard(s.read, pauseScreen)) }] : []),
    { text: 'New game', sure: SURE(), act: () => { play(s); s.restart(); } },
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
    update(ms) {
      if (!list) {
        if (controls.menu.some(k => k === 'ok' || k === 'click')) wait = Math.max(wait, 500);
        if ((wait -= ms) > 0) { controls.menu.length = 0; return; }
      }
      list ??= new List(page, [
        { text: 'Keep exploring', act: () => { play(s); s.retry(); } },
        { text: 'New game', sure: SURE(), act: () => { play(s); s.restart(); } },
      ], x + (touch ? 46 : 64), y + h - (touch ? 90 : 72), touch ? 280 : 190, touch ? 38 : 20);
      list.update();
    },
    destroy() { page.destroy(); },
  };
}
