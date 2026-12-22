// The workbench at a camp, where scrap becomes upgrades.
import type { GameScene } from './scene';
import type { Screen } from './screens';
import { controls } from './controls';
import { Page } from './menu';
import { INK } from './text';
import { UPGRADES, priceOf } from './upgrades';
import { sfx } from './sfx';
import { VIEW } from './view';

const COLS = 5, CELL = { w: 44, h: 60 };

export function workbench(s: GameScene): Screen {
  const page = new Page(s), x = 60, y = 52, w = 520, h = 256, gx = x + 24, gy = y + 66, tx = x + 266;
  page.shade(0.6);
  page.plate('panel', x, y, w, h);
  page.text(x + 24, y + 18, 'Workbench', INK.bright, 'title');
  page.pic('scrap', x + w - 38, y + 18).setOrigin(0);
  const purse = page.text(x + w - 42, y + 20, '', INK.gold).setOrigin(1, 0);
  const cells = UPGRADES.map((u, i) => {
    const cx = gx + (i % COLS) * CELL.w, cy = gy + Math.floor(i / COLS) * CELL.h;
    return {
      cx, cy, slot: page.pic('slot', cx, cy).setOrigin(0), icon: page.pic(`up-${u.id}`, cx + 4, cy + 4).setOrigin(0).setDepth(23),
      pips: u.levels.map((_, k) => page.pic('pip-off', cx + 16 + (k - (u.levels.length - 1) / 2) * 8, cy + 38)),
    };
  });
  page.plate('panel', tx - 14, y + 48, w - (tx - x) - 4, h - 86);
  const name = page.text(tx, y + 62, '', INK.bright), body = page.text(tx, y + 82, '').setLeftAlign().setMaxWidth(w - (tx - x) - 34), level = page.text(tx, y + 116, '', INK.good).setLeftAlign().setMaxWidth(w - (tx - x) - 34);
  const price = page.text(tx + 18, y + 188, ''), coin = page.pic('scrap', tx, y + 186).setOrigin(0), state = page.text(x + w - 32, y + 188, '').setOrigin(1, 0);
  const keys = page.text(VIEW.w / 2, y + h - 24, '', INK.dim).setOrigin(0.5, 0);

  let at = Math.max(0, UPGRADES.findIndex(u => { const p = priceOf(u, s.save.upgrades); return p !== null && p <= s.save.scrap; })), flash = 0;
  const draw = () => {
    purse.setText(String(s.save.scrap));
    UPGRADES.forEach((u, i) => {
      const have = s.save.upgrades[u.id] ?? 0, cost = priceOf(u, s.save.upgrades), c = cells[i];
      c.slot.setFrame(i === at ? 'slot-on' : 'slot');
      c.icon.setTint(i === at && flash > 0 && Math.floor(flash / 60) % 2 ? 0xffe3a0 : cost === null || cost <= s.save.scrap || have ? 0xffffff : 0x7d868c);
      c.pips.forEach((p, k) => p.setFrame(k < have ? 'pip-on' : 'pip-off'));
    });
    const u = UPGRADES[at], have = s.save.upgrades[u.id] ?? 0, cost = priceOf(u, s.save.upgrades);
    name.setText(u.name); body.setText(u.text.replace('{use}', controls.pad ? 'Up' : 'E'));
    keys.setText(controls.pad ? 'Choose with the stick     A: build     B: leave' : 'Choose with the arrows     Enter or E: build     Esc: leave');
    level.setText(cost === null ? 'Built.' : u.levels.length > 1 ? `Level ${have + 1}: ${u.levels[have].text}` : u.levels[have].text);
    coin.setVisible(cost !== null); price.setText(cost === null ? '' : String(cost)).setTint(cost !== null && cost > s.save.scrap ? INK.bad : INK.gold);
    state.setText(cost === null ? '' : cost > s.save.scrap ? `${cost - s.save.scrap} short` : controls.pad ? 'A: build' : 'Enter: build').setTint(cost !== null && cost > s.save.scrap ? INK.dim : INK.bright);
  };
  const buy = () => {
    const u = UPGRADES[at], cost = priceOf(u, s.save.upgrades);
    if (cost === null || cost > s.save.scrap) { sfx.no(); return; }
    s.buy(u.id, cost);
    flash = 480;
    sfx.buy();
  };
  draw();
  return {
    update(ms) {
      flash -= ms;
      const n = UPGRADES.length, before = at;
      const { x: mx, y: my, moved } = controls.mouse, over = cells.findIndex(c => mx >= c.cx - 4 && mx < c.cx + 38 && my >= c.cy - 4 && my < c.cy + 46);
      if (moved && over >= 0) at = over;
      for (const k of controls.menu.splice(0)) {
        if (k === 'back' || k === 'pause') { s.close(); return; }
        if (k === 'left') at = (at + n - 1) % n; else if (k === 'right') at = (at + 1) % n;
        else if (k === 'up' && at >= COLS) at -= COLS; else if (k === 'down' && at + COLS < n) at += COLS;
        else if (k === 'ok' || (k === 'click' && over === at)) buy();
      }
      if (at !== before) sfx.pick();
      draw();
    },
    destroy() { page.destroy(); },
  };
}
