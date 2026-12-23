// The workbench at a camp, where scrap becomes upgrades.
import type { GameScene } from './scene';
import type { Screen } from './screens';
import { controls } from './controls';
import { Page, beside } from './menu';
import { INK } from './text';
import type { Box } from './geom';
import { UPGRADES, priceOf } from './upgrades';
import { sfx } from './sfx';
import { VIEW } from './view';

const COLS = 5, CELL = { w: 44, h: 60 };

export function workbench(s: GameScene): Screen {
  const page = new Page(s), touch = controls.by === 'touch', w = 520, h = touch ? 276 : 256, x = (VIEW.w - w) / 2, y = touch ? 42 : 52, gx = x + 24, gy = y + 66, tx = x + 266;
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
  page.plate('panel', tx - 14, y + 48, w - (tx - x) - 4, 170);
  const name = page.text(tx, y + 62, '', INK.bright), body = page.text(tx, y + 82, '').setLeftAlign().setMaxWidth(w - (tx - x) - 34), level = page.text(tx, y + 116, '', INK.good).setLeftAlign().setMaxWidth(w - (tx - x) - 34);
  const price = page.text(tx + 18, y + 188, ''), coin = page.pic('scrap', tx, y + 186).setOrigin(0), state = page.text(x + w - 32, y + 188, '').setOrigin(1, 0);
  const keys = page.text(touch ? gx : VIEW.w / 2, y + h - (touch ? 36 : 24), '', INK.dim).setOrigin(touch ? 0 : 0.5, 0);
  // Thumbs get two buttons. The first tap on an upgrade only shows what it does.
  const build: Box = [x + w - 150, y + 172, 118, 34], leave: Box = [x + w - 150, y + h - 46, 118, 34];
  const button = (b: Box, text: string, plate: string) => [page.plate(plate, ...b), page.text(b[0] + b[2] / 2, b[1] + 10, text, INK.bright, 'title').setOrigin(0.5, 0)];
  const go = touch ? button(build, 'Build', 'slot-on') : [];
  if (touch) button(leave, 'Close', 'slot');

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
    name.setText(u.name); body.setText(u.text.replace('{use}', controls.say('E', 'Up', 'the kit button')));
    keys.setText(controls.say('Choose with the arrows     Enter or E: build     Esc: leave', 'Choose with the stick     A: build     B: leave', 'Tap an upgrade to see what it does'));
    level.setText(cost === null ? 'Built.' : u.levels.length > 1 ? `Level ${have + 1}: ${u.levels[have].text}` : u.levels[have].text);
    coin.setVisible(cost !== null); price.setText(cost === null ? '' : String(cost)).setTint(cost !== null && cost > s.save.scrap ? INK.bad : INK.gold);
    state.setText(cost === null ? '' : cost > s.save.scrap ? `${cost - s.save.scrap} short` : controls.say('Enter: build', 'A: build', '')).setTint(cost !== null && cost > s.save.scrap ? INK.dim : INK.bright);
    for (const o of go) o.setVisible(cost !== null && cost <= s.save.scrap);
  };
  const buy = () => {
    const u = UPGRADES[at], cost = priceOf(u, s.save.upgrades);
    if (cost === null || cost > s.save.scrap) { sfx('no'); return; }
    s.buy(u.id, cost);
    flash = 480;
    sfx('build');
  };
  draw();
  return {
    update(ms) {
      flash -= ms;
      const n = UPGRADES.length, before = at;
      const { x: mx, y: my, moved } = controls.mouse, over = cells.findIndex(c => mx >= c.cx - 4 && mx < c.cx + 38 && my >= c.cy - 4 && my < c.cy + 46);
      if (moved && over >= 0) at = over;
      const out = beside(x, y, w, h);
      for (const k of controls.menu.splice(0)) {
        if (k === 'back' || k === 'pause') { s.close(); return; }
        if (k === 'left') at = (at + n - 1) % n; else if (k === 'right') at = (at + 1) % n;
        else if (k === 'up' && at >= COLS) at -= COLS; else if (k === 'down' && at + COLS < n) at += COLS;
        else if (k === 'ok' || (k === 'click' && !touch && over === at)) buy();
        else if (k === 'click' && touch) {
          const on = ([bx, by, bw, bh]: Box) => mx >= bx && mx < bx + bw && my >= by && my < by + bh;
          if (on(build)) buy(); else if (on(leave) || out) { s.close(); return; }
        }
      }
      if (at !== before) sfx('pick');
      draw();
    },
    destroy() { page.destroy(); },
  };
}
