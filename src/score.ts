// Listens to the game: which music fits the moment, how tense it is, and whatever hums, hisses or burns nearby.
import { Crumble, type Lift } from './body';
import { TILE } from './geom';
import { CAMPS, areaAt } from './level';
import type { GameScene } from './scene';
import { listen, mixer, sfx, side } from './sfx';
import type { PlaceId } from './sound/air';
import type { ClipId } from './sound/clips';
import type { TuneId } from './sound/tunes';
import { VIEW } from './view';

/** ms the drums go on after the last enemy has lost sight of the hero. */
const UNEASE = 3500;

export class Score {
  private uneasy = 0;
  private middle = { x: 0, y: 0 };
  private readonly fallen = new WeakMap<Crumble, number>(); // how far each had crumbled when it was last looked at
  private readonly moved = new WeakMap<Lift, boolean>();

  /** Every frame, also while a menu is open. */
  update(s: GameScene, ms: number) {
    if (s.away) { mixer.sleep(); return; }
    mixer.rouse();
    const { player: p, screen } = s, { scrollX, scrollY } = s.cameras.main, area = areaAt(p.cx / TILE).id as TuneId & PlaceId, boss = s.boss && !s.boss.dead ? s.boss : null;
    this.middle = { x: scrollX + VIEW.w / 2, y: scrollY + VIEW.h / 2 };
    listen(this.middle.x);

    if (screen?.tune) mixer.tune(screen.tune, 1.6, true);
    else if (s.won) mixer.tune(null, 0.5); // one breath of silence
    else if (boss) mixer.tune('boss', 0.8, true);
    else mixer.tune(area);

    if (!screen) this.uneasy = s.enemies.some(e => !e.dead && e.alert) ? UNEASE : this.uneasy - ms;
    mixer.tension(screen?.tune ? 0 : boss ? Number(boss.angry) : s.locked ? 1 : this.uneasy > 0 ? 0.8 : 0);

    // Behind a menu, or after a fall, the music seems to come from the next room.
    if (s.fallen) mixer.muffle(420, 0.5); else if (screen && !screen.tune && !screen.clear) mixer.muffle(1000, 0.65); else mixer.muffle(20000, s.bench && !screen ? 0.7 : 1, 0.5);
    mixer.place(screen?.tune ? null : area);
    if (!screen) this.around(s);
    mixer.tick();
  }

  /** How loud something is at (x, y): the picture is about as wide as the ear reaches. */
  private near(x: number, y: number) { const d = Math.max(0, Math.hypot(x - this.middle.x, (y - this.middle.y) * 1.3) - 140); return 1 / (1 + (d / 130) ** 2); }
  private hum(what: object, id: ClipId, x: number, y: number, gain = 1, speed = 1) { const g = this.near(x, y); if (g > 0.05) mixer.hum(what, id, g * gain, side(x), speed); }

  private around(s: GameScene) {
    const { world, player: p } = s;
    for (const j of world.jets) { const now = world.jet(j); if (now) this.hum(j, j.kind, j.x + j.w / 2, j.y + j.h / 2, now === 2 ? 1 : 0.2, now === 2 ? 1 : 1.3); } // it hisses softly before it starts
    CAMPS.forEach((c, i) => { if (s.burns(i)) this.hum(c, 'fire', c.x * TILE, c.y * TILE - 20, 1.3); });
    for (const f of s.hazards.fires) this.hum(f, 'fire', f.x, f.y, 1.8, 1.2);
    for (const l of world.lifts) {
      const x = l.x + l.w / 2, near = this.near(x, l.y), moves = Math.abs(l.dx) + Math.abs(l.dy) > 0.05;
      if (moves) this.hum(l, 'winch', x, l.y);
      else if (near > 0.05 && this.moved.get(l)) sfx('clunk', x, near * 0.7); // it has arrived
      this.moved.set(l, moves);
    }
    for (const c of world.crumbles) {
      const was = this.fallen.get(c) ?? -1, x = c.x + c.w / 2, hold = Crumble.HOLD; // it only breaks under the hero, so it is always near
      if (was < 0 && c.t >= 0) sfx('crumble', x);
      if (was < hold && c.t >= hold) sfx('fall', x);
      this.fallen.set(c, c.t);
    }
    for (const e of s.enemies) if (e.flies) this.hum(e, 'rotor', e.cx, e.cy, 1.2);
    const { boss } = s;
    if (boss && !boss.dead && boss.state !== 'stunned') this.hum(boss, 'engine', boss.cx, boss.cy, boss.state === 'charge' ? 2 : 1.2, (boss.state === 'charge' ? 1.7 : boss.state.startsWith('tell') ? 1.3 : 1) * (boss.angry ? 1.15 : 1));
    if (p.sliding) this.hum(p, 'slide', p.cx, p.cy);
  }
}
