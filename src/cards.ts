// Cards that stop the game for a moment to show something that was found.
import type { GameScene } from './scene';
import type { Screen } from './screens';
import { controls } from './controls';
import { Page } from './menu';
import { INK } from './text';
import { sfx } from './sfx';
import { VIEW } from './view';
import { NOTES, type NoteId } from './story';
import { GEAR, type Gear } from './weapons';

/** Closes on any button, but not on one that was still being pressed when it opened. */
function closing(s: GameScene, page: Page, wait: number): Screen {
  let t = 0;
  return {
    update(ms) {
      if ((t += ms) < wait) { controls.menu.length = 0; return; }
      if (controls.menu.some(k => k === 'ok' || k === 'click' || k === 'back' || k === 'pause')) s.close();
    },
    destroy() { page.destroy(); },
  };
}

/** A new weapon: a picture, what it is good for, and the button. */
export function gearCard(s: GameScene, id: Gear): Screen {
  const page = new Page(s), { name, text, how } = GEAR[id], mid = VIEW.w / 2, w = 344, h = 206, y = 60;
  page.shade(0.6);
  page.plate('panel', mid - w / 2, y, w, h);
  page.text(mid, y + 17, 'You found', INK.gold).setOrigin(0.5, 0);
  page.text(mid, y + 31, name, INK.bright, 'title').setOrigin(0.5, 0);
  page.pic(`big-${id}`, mid, y + 88);
  page.text(mid, y + 130, text).setOrigin(0.5, 0).setMaxWidth(w - 60);
  page.text(mid, y + 164, controls.say(...how), INK.good).setOrigin(0.5, 0);
  page.text(mid, y + h - 22, controls.say('Enter: go on', 'A: go on', 'Tap to go on'), INK.dim).setOrigin(0.5, 0);
  return closing(s, page, 500);
}

/** A note on its paper. With more than one, they can be leafed through: from the pause menu, which is where `then` leads back to. */
export function noteCard(ids: NoteId[], then?: (s: GameScene) => Screen) {
  const at = { page: 0 };
  return (s: GameScene): Screen => {
    const page = new Page(s), touch = controls.by === 'touch', mid = VIEW.w / 2, w = 336, many = ids.length > 1;
    page.shade(0.6);
    const paper = page.plate('paper', mid - w / 2, 0, w, 100, 14, 'marks');
    const title = page.text(mid - w / 2 + 28, 0, '', 0x7a3f33, 'ink'), text = page.text(mid - w / 2 + 28, 0, '', 0x26262c, 'ink').setLeftAlign().setMaxWidth(w - 56);
    const count = page.text(mid + w / 2 - 28, 0, '', 0x7d7468, 'ink').setOrigin(1, 0);
    const how = page.text(mid, 0, controls.say(many ? 'Left and right: turn the page     Esc: back' : 'Enter: go on', many ? 'Left and right: turn the page     B: back' : 'A: go on', many ? 'Tap beside the paper to go back' : 'Tap to go on'), INK.dim).setOrigin(0.5, 0);
    // Thumbs turn the page with two buttons beside it.
    const turn = [mid - w / 2 - 66, mid + w / 2 + 14];
    if (many && touch) turn.forEach((x, i) => { page.plate('slot', x, 150, 52, 60); page.pic('arrow', x + 26, 180).setFlipX(!i); });
    let t = 0;
    const draw = () => {
      const note = NOTES[ids[at.page]];
      text.setText(note.text); title.setText(note.title); count.setText(many ? `${at.page + 1} / ${ids.length}` : '');
      const h = text.height + 74, y = Math.round((VIEW.h - h) / 2) - 8;
      paper.setY(y).setSize(w, h);
      title.setY(y + 22); count.setY(y + 22); text.setY(y + 44); how.setY(y + h + 12);
    };
    draw();
    sfx('paper');
    return {
      update(ms) {
        const { mouse: m } = controls, leaf = (d: number) => { at.page = (at.page + d + ids.length) % ids.length; sfx('paper'); draw(); };
        t += ms;
        for (const k of controls.menu.splice(0)) {
          if (t < 250) continue;
          const side = k !== 'click' || !touch || m.y < 140 || m.y > 220 ? -1 : turn.findIndex(x => m.x > x - 8 && m.x < x + 60);
          if (many && (k === 'left' || side === 0)) leaf(-1);
          else if (many && (k === 'right' || k === 'ok' || side === 1)) leaf(1);
          else if (['ok', 'click', 'back', 'pause'].includes(k)) { if (then) s.show(then); else s.close(); return; }
        }
      },
      destroy() { page.destroy(); },
    };
  };
}
