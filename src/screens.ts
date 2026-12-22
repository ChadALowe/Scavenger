// Screens that stop the game while they are open: the pause menu and the results. The workbench is in shop.ts.
import type { GameScene } from './scene';
import { controls } from './controls';
import { List, Page } from './menu';
import { INK } from './text';
import { isBlocked, isMuted, toggleMute } from './sfx';
import { VIEW } from './view';

export interface Screen { update(ms: number): void; destroy(): void }

export const clockText = (ms: number) => { const s = Math.floor(ms / 1000); return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`; };
export function fullScreen() {
  if (document.fullscreenElement) void document.exitFullscreen();
  else document.documentElement.requestFullscreen().catch(() => { /* not allowed in some embeds */ });
}

/** What it does, the keys, the gamepad button, and the upgrade it needs. */
const KEYS: [what: string, keys: string, pad: string, needs?: string][] = [
  ['Move', 'A D or arrows', 'Stick'], ['Jump', 'Space or W', 'A'], ['Attack', 'J or X', 'X'], ['Shoot', 'K or C', 'Y'], ['Dodge', 'L or Shift', 'B'], ['Drop down', 'S on a ledge', 'Down'],
  ['Workbench', 'E at a camp', 'Up'], ['Field kit', 'E', 'Up', 'kit'], ['Plunge', 'S and J in the air', 'Down and X', 'plunge'], ['Breach round', 'Hold K', 'Hold Y', 'breach'],
];

export function pauseScreen(s: GameScene): Screen {
  const page = new Page(s), x = 104, y = 58, w = 432, h = 244;
  page.shade(0.6);
  page.plate('panel', x, y, w, h);
  page.text(VIEW.w / 2, y + 16, 'Paused', INK.bright, 'title').setOrigin(0.5, 0);
  const list = new List(page, [
    { text: 'Resume', act: () => s.close() },
    { text: 'Back to the last camp', act: () => { s.close(); s.retry(); } },
    { text: 'Sound', value: () => (isMuted() ? 'off' : isBlocked() ? 'press a key' : 'on'), act: () => { toggleMute(); } },
    { text: 'Full screen', value: () => (document.fullscreenElement ? 'on' : 'off'), act: fullScreen },
    { text: 'New game', sure: 'Erase progress? Press again', act: () => { s.close(); s.restart(); } },
  ], x + 22, y + 52, 168);
  KEYS.filter(k => !k[3] || s.save.upgrades[k[3]]).forEach(([what, keys, pad], i) => { page.text(x + 232, y + 50 + i * 16, what, INK.dim); page.text(x + 312, y + 50 + i * 16, controls.pad ? pad : keys); });
  const { found } = s, line = [`Time ${clockText(s.save.ms)}`, `Deaths ${s.save.deaths}`, `Scrap finds ${found.got}/${found.all}`, `Secrets ${found.secrets}/${found.allSecrets}`];
  page.text(VIEW.w / 2, y + h - 30, line.join('     '), INK.good).setOrigin(0.5, 0);
  return {
    update() { if (controls.menu.some(k => k === 'back' || k === 'pause')) s.close(); else list.update(); },
    destroy() { page.destroy(); },
  };
}

export function resultsScreen(s: GameScene): Screen {
  const page = new Page(s), x = 160, y = 54, w = 320, h = 252, { found } = s;
  page.shade(0.55);
  page.plate('panel', x, y, w, h);
  page.text(VIEW.w / 2, y + 20, 'Way clear', INK.bright, 'title').setOrigin(0.5, 0);
  page.text(VIEW.w / 2, y + 42, 'The machine is scrap. The road is open.').setOrigin(0.5, 0);
  const rows = [['Time', clockText(s.save.ms)], ['Deaths', String(s.save.deaths)], ['Scrap finds', `${found.got} of ${found.all}`], ['Secrets', `${found.secrets} of ${found.allSecrets}`]];
  rows.forEach(([a, b], i) => { page.text(x + 70, y + 72 + i * 20, a, INK.dim); page.text(x + w - 70, y + 72 + i * 20, b, INK.gold).setOrigin(1, 0); });
  // The choices only come once the player has stopped pressing buttons, or the last swings of the fight would choose for them.
  let list: List | null = null, wait = 900;
  return {
    update(ms) {
      if (!list) {
        if (controls.menu.some(k => k === 'ok' || k === 'click')) wait = Math.max(wait, 500);
        if ((wait -= ms) > 0) { controls.menu.length = 0; return; }
      }
      list ??= new List(page, [
        { text: 'Keep exploring', act: () => { s.close(); s.retry(); } },
        { text: 'New game', sure: 'Erase progress? Press again', act: () => { s.close(); s.restart(); } },
      ], x + 64, y + h - 72, 190, 20);
      list.update();
    },
    destroy() { page.destroy(); },
  };
}
