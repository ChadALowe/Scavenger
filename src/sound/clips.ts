// Every effect of the game, as a recipe. `level` is how loud it gets, in LUFS, whatever is in it. What is heard often has several `takes`.
import { A, BELL, Clip, E, GLASS, I, O, PIPE, PLATE, RATE, SKIN, U, WOOD } from './clip';
import { pitch } from './dsp';
import { INSTRUMENTS, type InstrumentId } from './voices';

interface Recipe { ms: number; level: number; takes?: number; /** Goes on and on: ms at its end that melt into its start. */ loop?: number; make: (c: Clip, take: number) => void }

/** A few notes from the instruments of the music: note, ms, strength. */
function notes(c: Clip, id: InstrumentId, list: [note: string, at: number, power?: number][], seconds = 3) {
  const l = c.d, r = new Float32Array(l.length);
  for (const [name, ms, power = 0.7] of list) {
    const at = Math.round(ms * RATE / 1000);
    for (const v of INSTRUMENTS[id]({ note: pitch(name), power, seconds, pan: 0, rate: RATE, rnd: c.rnd })) for (let i = at; i < l.length && v.run(l, r, i, Math.min(1024, l.length - i)); i += 1024);
  }
}
/** The blow behind most things that hit. */
const thump = (c: Clip, from: number, to: number, ms: number, gain = 1, at = 0) => c.tone({ at, from, to, ms, glide: ms * 0.35, gain });
const step = (level: number, make: Recipe['make']): Recipe => ({ ms: 260, level, takes: 5, make });
/** A blade through the air. */
const swish = (c: Clip, low: number, high: number, ms: number) => { const f = c.near(1, 0.08); c.hiss({ from: low * f, to: high * f, ms: ms * 0.7, glide: ms * 0.5, attack: ms * 0.28, q: 1.6 }).hiss({ at: ms * 0.2, from: high * 1.5 * f, to: high * f, ms: ms * 0.5, attack: ms * 0.2, q: 3, gain: 0.4 }); };
/** A shot: crack, blow, and what rolls away over the ruins. */
const shot = (c: Clip, big: number) => {
  c.hiss({ kind: 'low', from: 9000, to: 700 / big, ms: 110 * big, glide: 70 * big, attack: 0.2, gain: 1.2 });
  thump(c, 340 / big, 58 / big ** 0.5, 130 * big, 1.1);
  c.drive(2.6).hiss({ at: 30, kind: 'low', from: 1500, to: 320, ms: 430 * big, gain: 0.13, attack: 20 });
};
const debris = (c: Clip, n: number, ms: number, base: number, gain: number, from = 0) => c.many(n, ms, at => c.hiss({ at, from: c.near(base, 0.5), ms: c.near(38, 0.5), q: 1.8, gain: gain * c.rnd(), attack: 0.5 }), from);
const blast = (c: Clip, big: number) => {
  c.hiss({ kind: 'low', from: 7000, to: 130, ms: 620 * big, glide: 300 * big, attack: 0.5, gain: 1.3 });
  thump(c, 150, 31, 640 * big, 1.5);
  c.drive(3.2);
  debris(c, Math.round(18 * big), 700 * big, 1700, 0.3, 90);
};
const metal = (c: Clip, base: number, ms: number, gain = 1, at = 0) => c.ring({ at, base: c.near(base, 0.1), set: PLATE, ms, gain, damp: 0.35, tilt: 0.35, spread: 0.03 });
/** Claws that click faster and faster, for `ms`. */
const clicks = (c: Clip, n: number, ms: number, at: number) => { for (let i = 0; i < n; i++) { const t = at + ms * (1 - (1 - i / n) ** 1.7); c.ring({ at: t, base: c.near(1250 + i * 26, 0.12), set: WOOD, ms: 34, gain: 0.6 }).hiss({ at: t, from: 3600, ms: 8, gain: 0.3 }); } };
/** Its opinion. */
const squeak = (c: Clip, from: number, to: number, ms: number, at = 0) => c.tone({ at, from: c.near(from, 0.06), to, ms: ms * 0.6, hold: ms * 0.4, attack: 12, glide: ms, fm: 1.1, ratio: 1.5, shiver: [26, 0.7], gain: 0.5 });
/** Burnt clay: rings like metal, but not for long. */
const clay = (c: Clip, base: number, gain: number, at = 0) => c.ring({ at, base, set: [1, 1.83, 2.67, 3.91, 5.2], ms: 105, gain, damp: 0.4, tilt: 0.4, spread: 0.04 });

export const CLIPS = {
  // --- the hero ------------------------------------------------------------------
  'step-stone': step(-31, c => { c.hiss({ from: c.near(1500, 0.2), to: 800, ms: 42, q: 0.9 }); thump(c, c.near(150), 80, 50, 0.7); c.many(3, 60, at => c.hiss({ at, from: c.near(3600, 0.3), ms: 12, q: 2, gain: 0.3 }), 10); }),
  'step-dirt': step(-31, c => { c.hiss({ from: c.near(900, 0.2), ms: 60, q: 0.7, gain: 0.7 }); thump(c, c.near(120), 70, 55, 0.6); c.many(9, 90, at => c.hiss({ at, from: c.near(2600, 0.5), ms: 14, q: 1.6, gain: 0.5 * c.rnd() }), 4, 1.2); }),
  'step-wood': step(-31, c => { c.ring({ base: c.near(205, 0.12), set: WOOD, ms: 105, gain: 1, damp: 0.7 }); c.hiss({ from: 700, ms: 34, q: 0.8, gain: 0.4 }); thump(c, 110, 75, 60, 0.5); }),
  'step-metal': step(-31, c => { metal(c, 360, 170, 0.7); c.hiss({ from: 1900, ms: 24, gain: 0.35 }); thump(c, 140, 90, 60, 0.7); }),
  land: { ms: 320, level: -26, takes: 3, make: c => { thump(c, c.near(135), 52, 150, 1); c.hiss({ from: 1100, to: 420, ms: 95, q: 0.7, gain: 0.7 }); debris(c, 5, 110, 2400, 0.35, 15); } },
  jump: { ms: 260, level: -29, takes: 3, make: c => { c.hiss({ from: 700, to: 1700, ms: 110, attack: 26, q: 1.1 }); thump(c, c.near(150), 95, 60, 0.45); } },
  dodge: { ms: 420, level: -24, takes: 3, make: c => { c.hiss({ from: 420, to: c.near(1500), ms: 190, glide: 120, attack: 60, q: 1.2 }).hiss({ at: 40, from: 2600, to: 1100, ms: 170, attack: 50, q: 0.8, gain: 0.35, rough: 0.7, grain: 55 }); } },
  slide: { ms: 900, level: -33, loop: 250, make: c => { c.hiss({ from: 1500, ms: 9e5, q: 1.1, rough: 0.75, grain: 60 }).hiss({ from: 420, ms: 9e5, q: 0.9, gain: 0.6, rough: 0.6, grain: 26 }); } },
  swing1: { ms: 300, level: -24, takes: 3, make: c => { swish(c, 900, 3000, 170); c.ring({ at: 40, base: c.near(4100, 0.05), set: [1, 1.52], ms: 180, gain: 0.05 }); } },
  swing2: { ms: 300, level: -24, takes: 3, make: c => { swish(c, 2500, 1000, 175); c.ring({ at: 40, base: c.near(3700, 0.05), set: [1, 1.52], ms: 180, gain: 0.05 }); } },
  swing3: { ms: 420, level: -21, takes: 3, make: c => { swish(c, 520, 2500, 270); thump(c, 110, 70, 160, 0.25, 60); c.ring({ at: 90, base: c.near(3300, 0.05), set: [1, 1.52, 2.1], ms: 260, gain: 0.06 }); } },
  heave: { ms: 520, level: -21, takes: 3, make: c => { swish(c, 230, c.near(860), 380); thump(c, 85, 60, 220, 0.4, 90); } },
  slam: { ms: 900, level: -11, takes: 2, make: c => { thump(c, 125, 36, 430, 1.4); c.hiss({ kind: 'low', from: 2600, to: 180, ms: 280, glide: 120, attack: 0.5, gain: 1 }); metal(c, 250, 330, 0.5); c.drive(2.4); debris(c, 14, 420, 1500, 0.35, 40); } },
  plunge: { ms: 420, level: -23, takes: 2, make: c => { c.hiss({ from: 2700, to: 480, ms: 280, glide: 240, attack: 30, q: 2 }); } },
  /** The blade goes into something soft, into metal, or into leaves. */
  'hit-flesh': { ms: 260, level: -15, takes: 4, make: c => { thump(c, c.near(210), 66, 115, 1.2); c.hiss({ from: c.near(1500, 0.2), to: 480, ms: 85, q: 0.8, attack: 0.5, gain: 1 }).hiss({ kind: 'high', from: 4200, ms: 42, gain: 0.35, attack: 0.5 }); c.drive(1.8); } },
  'hit-metal': { ms: 480, level: -15, takes: 4, make: c => { metal(c, 640, 330, 0.9); thump(c, c.near(200), 70, 110, 1); c.hiss({ from: 2900, to: 1300, ms: 55, q: 0.8, attack: 0.3, gain: 0.8 }); c.drive(1.7); } },
  'hit-plant': { ms: 300, level: -16, takes: 4, make: c => { c.hiss({ from: c.near(900, 0.2), to: 260, ms: 130, q: 2.2, attack: 1, rough: 0.6, grain: 90 }); thump(c, 190, 80, 90, 0.8); c.many(6, 110, at => c.tone({ at, from: c.near(420, 0.4), to: 900, ms: 26, gain: 0.35 }), 10); } },
  /** It does not go through. */
  clank: { ms: 800, level: -15, takes: 4, make: c => { c.ring({ base: c.near(980, 0.14), set: PIPE, ms: 560, gain: 0.9, damp: 0.6, spread: 0.03 }); metal(c, 520, 240, 0.5); c.hiss({ from: 3600, ms: 26, attack: 0.2, gain: 0.7 }); thump(c, 170, 90, 60, 0.6); } },
  /** Something that was shot at the hero goes back. */
  back: { ms: 1000, level: -14, takes: 3, make: c => { c.ring({ base: c.near(1760, 0.03), set: BELL, ms: 850, gain: 0.8, damp: 0.4 }); c.ring({ base: 980, set: PIPE, ms: 300, gain: 0.5 }); c.hiss({ at: 20, from: 1200, to: 4200, ms: 160, attack: 30, q: 2, gain: 0.35 }); thump(c, 200, 90, 70, 0.7); } },
  shoot: { ms: 700, level: -12, takes: 4, make: c => { shot(c, c.near(1, 0.06)); c.ring({ at: 75, base: 2300, set: PIPE, ms: 60, gain: 0.06 }); } },
  scatter: { ms: 1100, level: -9.5, takes: 3, make: c => { shot(c, 1.75); thump(c, 95, 38, 300, 0.5); c.ring({ at: 260, base: 1500, set: PIPE, ms: 70, gain: 0.07 }).ring({ at: 345, base: 1150, set: PIPE, ms: 90, gain: 0.09 }); } },
  empty: { ms: 180, level: -27, takes: 2, make: c => { for (const at of [0, 62]) c.ring({ at, base: c.near(at ? 1500 : 2100, 0.05), set: PIPE, ms: 40, gain: 0.8 }).hiss({ at, from: 3300, ms: 12, gain: 0.5 }); } },
  ready: { ms: 650, level: -23, make: c => { c.ring({ base: 1245, set: GLASS, ms: 420, gain: 0.5 }).ring({ at: 85, base: 1865, set: GLASS, ms: 520, gain: 0.7 }); } },
  breach: { ms: 1300, level: -8, takes: 2, make: c => { shot(c, 2.1); thump(c, 210, 34, 520, 1); c.hiss({ from: 900, to: 5200, ms: 420, attack: 8, q: 3, gain: 0.35 }); c.drive(1.6); } },
  toss: { ms: 300, level: -28, takes: 2, make: c => { swish(c, 600, 1500, 190); c.ring({ at: 12, base: c.near(2900, 0.05), set: GLASS, ms: 70, gain: 0.12 }); } },
  glass: { ms: 1300, level: -11.5, takes: 3, make: c => {
    c.many(16, 150, (at, i) => c.ring({ at, base: c.near(3300, 0.5), set: GLASS, ms: 60 + i * 9, gain: 0.32 }));
    c.hiss({ kind: 'high', from: 4800, ms: 100, attack: 0.3, gain: 0.7 }); thump(c, 180, 50, 200, 0.8);
    c.hiss({ at: 40, kind: 'low', from: 380, to: 1500, ms: 700, glide: 130, attack: 90, gain: 0.8, rough: 0.35, grain: 22 }); c.drive(1.5);
  } },
  mend: { ms: 600, level: -30, make: c => { c.many(3, 380, at => c.hiss({ at, from: c.near(1700, 0.25), ms: 130, attack: 28, q: 1, rough: 0.8, grain: 70, gain: 0.8 }), 0, 1); } },
  mended: { ms: 1500, level: -23, make: c => notes(c, 'lead', [['D4', 0, 0.5], ['A4', 90, 0.5], ['D5', 180, 0.6]]) },
  swap: { ms: 380, level: -26, takes: 2, make: c => { c.hiss({ from: 1300, ms: 70, attack: 14, rough: 0.6, grain: 80, gain: 0.6 }).ring({ at: 70, base: c.near(720, 0.08), set: PIPE, ms: 120, gain: 0.6 }).ring({ at: 135, base: c.near(430, 0.08), set: PLATE, ms: 140, gain: 0.6 }); } },
  close: { ms: 700, level: -22, takes: 2, make: c => { c.hiss({ from: 2200, to: 7200, ms: 240, attack: 50, q: 4 }).ring({ at: 40, base: 2637, set: GLASS, ms: 520, gain: 0.35 }); } },
  won: { ms: 800, level: -27, make: c => notes(c, 'kalimba', [['A4', 0, 0.6], ['D5', 70, 0.7]]) },
  hurt: { ms: 420, level: -12.5, takes: 3, make: c => { thump(c, c.near(215), 55, 190, 1.3); c.hiss({ kind: 'low', from: 2300, to: 380, ms: 120, attack: 0.5, gain: 0.9 }); c.drive(2).throat({ at: 18, from: c.near(230), to: 150, ms: 150, hold: 45, mouth: A, then: O, breath: 0.5, gain: 0.55 }); } },
  die: { ms: 1500, level: -12, make: c => { thump(c, 170, 34, 700, 1.4); c.hiss({ kind: 'low', from: 2200, to: 160, ms: 420, attack: 1, gain: 0.8 }); c.drive(2).throat({ at: 30, from: 225, to: 105, ms: 420, hold: 90, mouth: A, then: U, breath: 0.6, gain: 0.5 }); thump(c, 95, 48, 160, 0.7, 520); c.hiss({ at: 520, from: 700, ms: 120, gain: 0.35 }); } },
  splash: { ms: 1100, level: -17, takes: 2, make: c => { c.hiss({ kind: 'low', from: 4200, to: 500, ms: 460, attack: 6, gain: 0.9 }).hiss({ at: 90, from: 1700, to: 900, ms: 420, attack: 60, gain: 0.35, rough: 0.8, grain: 60 }); thump(c, 130, 60, 160, 0.7); c.many(16, 620, at => { const f = c.near(560, 0.6); c.tone({ at, from: f, to: f * 1.9, ms: 40, attack: 4, gain: 0.3 }); }, 90, 1.3); } },

  // --- warnings and enemies ---------------------------------------------------------
  /** The same for everyone, as the orange glow is: get out of the way. */
  tell: { ms: 320, level: -20, takes: 2, make: c => { c.tone({ from: 760, to: 1040, ms: 150, glide: 80, attack: 3, fm: 0.9, ratio: 2.01 }).ring({ base: 2080, set: GLASS, ms: 160, gain: 0.35 }); } },
  'hound-tell': { ms: 620, level: -19, takes: 3, make: c => { c.throat({ from: c.near(72), to: 118, ms: 200, hold: 260, attack: 60, mouth: [520, 1050, 2300], then: [680, 1300, 2500], breath: 0.5, rough: 0.75, grain: 27 }); } },
  'hound-leap': { ms: 340, level: -16, takes: 3, make: c => { c.throat({ from: c.near(265), to: 150, ms: 120, hold: 40, attack: 5, mouth: [760, 1400, 2700], then: [480, 1000, 2400], breath: 0.7, rough: 0.35, grain: 60 }); c.drive(1.7); } },
  'hound-die': { ms: 760, level: -19, takes: 2, make: c => { c.throat({ from: c.near(560), to: 330, ms: 150, hold: 60, mouth: [700, 1500, 2700], breath: 0.3 }).throat({ at: 230, from: 470, to: 210, ms: 230, hold: 60, mouth: [600, 1300, 2600], breath: 0.4, gain: 0.7 }); thump(c, 120, 60, 130, 0.5, 330); } },
  'scavenger-tell': { ms: 360, level: -22, takes: 2, make: c => { for (const [at, f] of [[0, 1250], [125, 900]]) c.ring({ at, base: c.near(f, 0.04), set: PIPE, ms: 90, gain: 0.8 }).hiss({ at, from: 2600, ms: 26, gain: 0.7 }); } },
  'scavenger-shot': { ms: 900, level: -14, takes: 3, make: c => { shot(c, c.near(1.3, 0.05)); c.through('low', 5200); } },
  'scavenger-die': { ms: 760, level: -18, takes: 3, make: c => { c.throat({ from: c.near(165), to: 88, ms: 200, hold: 70, mouth: A, then: O, breath: 0.6, rough: 0.2 }); thump(c, 105, 52, 170, 0.9, 340); c.hiss({ at: 340, from: 900, ms: 90, gain: 0.45 }); } },
  'brute-tell': { ms: 900, level: -16, takes: 2, make: c => { c.throat({ from: c.near(54), to: 84, ms: 220, hold: 440, attack: 130, mouth: [380, 820, 2100], then: [560, 1050, 2300], breath: 0.4, rough: 0.6, grain: 21 }).hiss({ at: 60, from: 950, to: 1500, ms: 200, hold: 300, attack: 120, q: 5, rough: 0.9, grain: 34, gain: 0.25 }); } },
  'brute-slam': { ms: 1100, level: -9.5, takes: 2, make: c => { thump(c, 140, 33, 560, 1.5); c.hiss({ kind: 'low', from: 3600, to: 160, ms: 380, glide: 160, attack: 0.5, gain: 1.1 }); metal(c, 190, 520, 0.6); c.drive(2.8); debris(c, 20, 560, 1500, 0.35, 50); } },
  'brute-die': { ms: 1700, level: -12, make: c => { c.throat({ from: 92, to: 46, ms: 420, hold: 160, mouth: A, then: O, breath: 0.5, rough: 0.6, grain: 24, gain: 0.8 }); c.many(9, 620, at => metal(c, c.near(330, 0.5), 340, 0.5, at), 260, 1.2); thump(c, 120, 34, 420, 1.3, 520); c.drive(1.8); } },
  'warden-tell': { ms: 720, level: -18, takes: 2, make: c => { c.hiss({ from: 1100, to: 1700, ms: 160, hold: 330, attack: 60, q: 4, rough: 0.95, grain: 38 }); metal(c, 230, 420, 0.35, 20); c.throat({ at: 250, from: 118, to: 150, ms: 110, hold: 60, mouth: O, then: A, breath: 0.4, gain: 0.5 }); } },
  'warden-bash': { ms: 620, level: -17, takes: 2, make: c => { swish(c, 350, 1500, 260); metal(c, 210, 330, 0.5, 70); } },
  'warden-break': { ms: 1300, level: -11.5, takes: 2, make: c => { metal(c, 270, 820, 1); c.ring({ base: 820, set: PIPE, ms: 700, gain: 0.7 }).hiss({ from: 3200, to: 900, ms: 150, attack: 0.3, gain: 1 }); thump(c, 170, 46, 260, 1.2); c.drive(2); c.many(6, 500, at => metal(c, 640, 180, 0.2, at), 160, 1); } },
  'warden-die': { ms: 1300, level: -14, make: c => { c.throat({ from: 150, to: 74, ms: 260, hold: 80, mouth: A, then: U, breath: 0.6 }); metal(c, 200, 700, 0.9, 420); thump(c, 120, 42, 240, 1.1, 420); c.many(5, 380, at => metal(c, 330, 260, 0.35, at), 470, 1); } },
  'crawler-tell': { ms: 620, level: -20, takes: 3, make: c => { for (let i = 0, at = 0; i < 15; i++, at += 38 - i * 1.4) c.ring({ at, base: c.near(1500 + i * 60, 0.12), set: WOOD, ms: 26, gain: 0.5 + i * 0.03 }).hiss({ at, from: 3800, ms: 9, gain: 0.3 }); c.throat({ from: 210, to: 420, ms: 160, hold: 300, attack: 120, mouth: [900, 2100, 3300], breath: 1.4, rough: 0.5, grain: 30, gain: 0.3 }); } },
  'crawler-drop': { ms: 460, level: -21, takes: 2, make: c => { c.throat({ from: 520, to: 260, ms: 240, hold: 60, attack: 20, mouth: [1100, 2300, 3500], then: [700, 1700, 3000], breath: 1.6, rough: 0.6, grain: 45 }); } },
  'crawler-land': { ms: 420, level: -17, takes: 2, make: c => { thump(c, 140, 52, 150, 1.2); c.hiss({ from: 800, to: 300, ms: 130, q: 1.4, rough: 0.5, grain: 70, gain: 0.8 }); c.many(7, 200, at => c.ring({ at, base: c.near(1700, 0.3), set: WOOD, ms: 28, gain: 0.35 }), 30, 1.2); } },
  'crawler-die': { ms: 760, level: -17, takes: 2, make: c => { c.throat({ from: 640, to: 190, ms: 330, hold: 50, attack: 6, mouth: [1200, 2400, 3500], then: [600, 1500, 2900], breath: 1.3, rough: 0.6, grain: 38 }); c.many(12, 380, at => c.ring({ at, base: c.near(1300, 0.4), set: WOOD, ms: 30, gain: 0.5 }), 60, 1.3); } },
  'spitter-tell': { ms: 820, level: -19, takes: 2, make: c => { c.throat({ from: 46, to: 120, ms: 150, hold: 440, attack: 160, mouth: [260, 700, 1800], then: [620, 1500, 2600], breath: 0.6, rough: 0.7, grain: 15 }); c.many(10, 520, at => { const f = c.near(330, 0.4) + at * 0.5; c.tone({ at, from: f, to: f * 1.7, ms: 42, attack: 5, gain: 0.3 }); }, 0, 0.8); } },
  'spitter-spit': { ms: 460, level: -16, takes: 2, make: c => { c.tone({ from: 150, to: 640, ms: 120, glide: 70, gain: 1 }).hiss({ from: 900, to: 2600, ms: 120, q: 1.2, attack: 3, gain: 0.8 }); thump(c, 180, 80, 90, 0.8); } },
  'spitter-die': { ms: 1100, level: -18, make: c => { c.throat({ from: 190, to: 42, ms: 520, hold: 120, mouth: [700, 1500, 2700], then: [260, 700, 2000], breath: 0.8, rough: 0.6, grain: 19 }); c.hiss({ at: 200, from: 1500, to: 600, ms: 480, attack: 90, rough: 0.8, grain: 48, gain: 0.5 }); } },
  puff: { ms: 760, level: -21, takes: 3, make: c => { c.hiss({ from: c.near(620, 0.1), to: 1500, ms: 420, attack: 22, q: 0.7, rough: 0.35, grain: 34 }); thump(c, 150, 90, 90, 0.5); } },
  'magpie-tell': { ms: 640, level: -21, takes: 2, make: c => { for (let i = 0; i < 6; i++) c.tone({ at: i * 82, from: i % 2 ? 1180 : 1570, ms: 60, hold: 26, attack: 4, shape: 'square', gain: 0.6 }); c.through('low', 3800); } },
  'magpie-drop': { ms: 620, level: -23, takes: 2, make: c => { c.tone({ from: 1500, to: 430, ms: 420, glide: 480, hold: 60, attack: 12, shiver: [9, 0.4] }).ring({ base: 1900, set: PIPE, ms: 90, gain: 0.5 }); } },
  'magpie-die': { ms: 1000, level: -15, takes: 2, make: c => { c.tone({ from: 460, to: 70, ms: 620, glide: 560, shape: 'saw', shiver: [23, 1.2], gain: 0.7 }); c.many(5, 340, at => metal(c, 780, 200, 0.4, at), 60, 1); c.hiss({ from: 2400, to: 500, ms: 210, attack: 1, gain: 0.7 }); thump(c, 160, 48, 180, 0.8, 430); metal(c, 420, 300, 0.6, 430); } },
  beep: { ms: 110, level: -22, make: c => { c.tone({ from: 1480, ms: 46, hold: 26, attack: 2, fm: 0.6, ratio: 2 }); } },
  boom: { ms: 1700, level: -9, takes: 3, make: c => blast(c, 1) },
  powder: { ms: 1000, level: -11, takes: 2, make: c => blast(c, 0.55) },

  // --- Nine --------------------------------------------------------------------------
  'boss-wake': { ms: 2200, level: -11, make: c => { c.tone({ from: 24, to: 52, ms: 500, hold: 1100, glide: 900, attack: 60, shape: 'saw', gain: 1.1 }).tone({ from: 98, ms: 420, hold: 780, attack: 150, at: 260, shape: 'saw', gain: 0.6 }).tone({ from: 139, ms: 420, hold: 780, attack: 150, at: 260, shape: 'saw', gain: 0.55 }); c.hiss({ from: 300, to: 900, ms: 600, hold: 900, attack: 300, rough: 0.7, grain: 24, gain: 0.7 }); c.drive(2.4); metal(c, 160, 900, 0.5, 40); } },
  'boss-charge': { ms: 900, level: -14, make: c => { c.tone({ from: 34, to: 92, ms: 160, hold: 620, glide: 640, attack: 60, shape: 'saw', shiver: [17, 0.7] }).tone({ from: 68, to: 184, ms: 160, hold: 620, glide: 640, attack: 90, shape: 'saw', gain: 0.6 }).hiss({ from: 500, to: 2300, ms: 160, hold: 560, glide: 640, attack: 120, gain: 0.5, rough: 0.5, grain: 40 }); c.drive(2); } },
  'boss-leap': { ms: 760, level: -16, make: c => { c.hiss({ kind: 'high', from: 1900, ms: 180, hold: 330, attack: 40, gain: 0.7 }); metal(c, 300, 240, 0.8, 20); c.tone({ from: 60, to: 120, ms: 180, hold: 300, shape: 'saw', attack: 60, gain: 0.7 }); } },
  'boss-land': { ms: 1500, level: -7.5, takes: 2, make: c => { thump(c, 120, 27, 760, 1.7); c.hiss({ kind: 'low', from: 4200, to: 130, ms: 520, glide: 220, attack: 0.5, gain: 1.2 }); metal(c, 140, 760, 0.8); c.drive(3.4); debris(c, 26, 760, 1400, 0.35, 60); } },
  'boss-volley': { ms: 900, level: -12, make: c => { for (let i = 0; i < 4; i++) { const at = i * 74; thump(c, 300 - i * 20, 90, 110, 1, at); c.hiss({ at, from: 900 + i * 260, to: 2100, ms: 90, attack: 1, gain: 0.6 }); metal(c, 480, 160, 0.4, at); } c.drive(1.7); } },
  'boss-stun': { ms: 1600, level: -13, make: c => { metal(c, 170, 900, 1); thump(c, 150, 36, 420, 1.3); c.tone({ at: 120, from: 210, to: 38, ms: 900, glide: 1000, hold: 60, shape: 'saw', gain: 0.7, shiver: [11, 1] }); c.many(14, 1100, at => c.hiss({ at, from: c.near(4200, 0.3), ms: 22, gain: 0.5, q: 0.7 }), 100, 1); c.drive(1.6); } },
  'boss-angry': { ms: 2000, level: -11, make: c => { c.hiss({ from: 2500, to: 3400, ms: 520, hold: 720, attack: 130, q: 6, gain: 0.8 }).throat({ from: 62, to: 118, ms: 520, hold: 700, attack: 90, mouth: [420, 900, 2200], then: [760, 1300, 2600], breath: 0.5, rough: 0.6, grain: 23, gain: 1.6 }).tone({ from: 49, to: 73, ms: 520, hold: 700, attack: 70, shape: 'saw', gain: 0.9 }); c.drive(2.2); } },
  'boss-die': { ms: 4200, level: -7, make: c => {
    for (const [at, big] of [[0, 1], [380, 0.7], [700, 0.8], [1180, 1.5]]) { c.hiss({ at, kind: 'low', from: 6500, to: 120, ms: 700 * big, glide: 320 * big, attack: 0.5, gain: 1.1 * big }); thump(c, 140, 29, 760 * big, 1.4 * big, at); }
    c.tone({ from: 160, to: 24, ms: 1500, hold: 700, glide: 2200, shape: 'saw', gain: 0.6, shiver: [7, 1.4] }); c.many(18, 2000, at => metal(c, c.near(260, 0.6), 600, 0.45, at), 100, 1); c.drive(3); debris(c, 40, 2400, 1500, 0.25, 400);
  } },
  engine: { ms: 1800, level: -25, loop: 500, make: c => { c.tone({ from: 43, ms: 9e5, shape: 'saw', gain: 1 }).tone({ from: 64.6, ms: 9e5, shape: 'saw', gain: 0.6 }).tone({ from: 86.7, ms: 9e5, shape: 'saw', gain: 0.45, shiver: [6, 0.3] }).hiss({ from: 520, ms: 9e5, q: 0.8, gain: 0.7, rough: 0.8, grain: 21 }); c.drive(1.8).through('low', 1900); } },

  // --- the permanent guest: brass, crystal and claws ------------------------------------
  crystal: { ms: 700, level: -23, takes: 5, make: c => { c.many(5, 60, (at, i) => c.ring({ at, base: c.near(3500, 0.35), set: GLASS, ms: 110 + i * 40, gain: 0.45 })); c.hiss({ kind: 'high', from: 5200, ms: 34, attack: 0.3, gain: 0.5 }); } },
  'chandelier-wake': { ms: 2600, level: -12, make: c => { c.many(34, 1500, (at, i) => c.ring({ at, base: c.near(2300 + i * 40, 0.3), set: GLASS, ms: 420, gain: 0.3 }), 0, 0.8); for (let i = 0; i < 9; i++) c.ring({ at: i * 74, base: c.near(1500, 0.2), set: PIPE, ms: 110, gain: 0.45 }); clicks(c, 16, 420, 900); c.ring({ at: 60, base: 196, set: BELL, ms: 2100, gain: 0.55 }); c.throat({ at: 700, from: 64, to: 128, ms: 340, hold: 420, attack: 200, mouth: [420, 1300, 2900], then: [700, 1900, 3300], breath: 0.7, rough: 0.7, grain: 31, gain: 0.8 }); thump(c, 120, 46, 300, 0.6); } },
  'chandelier-tell': { ms: 620, level: -19, takes: 3, make: c => { clicks(c, 11, 360, 0); c.many(9, 420, at => c.ring({ at, base: c.near(3100, 0.25), set: GLASS, ms: 200, gain: 0.3 }), 0, 0.8); } },
  'chandelier-step': step(-28, c => { c.ring({ base: c.near(620, 0.15), set: WOOD, ms: 60, gain: 0.9 }).hiss({ from: 3100, ms: 10, gain: 0.35 }); thump(c, c.near(140), 85, 60, 0.6); c.many(2, 90, at => c.ring({ at, base: c.near(3700, 0.3), set: GLASS, ms: 130, gain: 0.16 }), 12); }),
  'chandelier-drop': { ms: 760, level: -16, takes: 2, make: c => { for (let i = 0; i < 7; i++) c.ring({ at: i * 24, base: c.near(1700 - i * 90, 0.1), set: PIPE, ms: 90, gain: 0.5 }); c.hiss({ at: 40, from: 2400, to: 380, ms: 330, glide: 300, attack: 50, q: 1.3 }); c.many(8, 330, at => c.ring({ at, base: c.near(3000, 0.3), set: GLASS, ms: 160, gain: 0.2 }), 20, 1); } },
  'chandelier-land': { ms: 2000, level: -9, takes: 2, make: c => { thump(c, 135, 34, 560, 1.4); c.hiss({ kind: 'low', from: 3200, to: 170, ms: 340, glide: 150, attack: 0.5, gain: 1 }); metal(c, 210, 620, 0.7); c.drive(2.6); c.ring({ base: 311, set: BELL, ms: 1500, gain: 0.32 }).many(20, 700, at => c.ring({ at, base: c.near(3200, 0.45), set: GLASS, ms: 200, gain: 0.2 }), 20); } },
  /** Against a wall, in the middle of a spin. */
  'chandelier-ring': { ms: 1900, level: -14, takes: 3, make: c => { c.ring({ base: c.near(392, 0.05), set: BELL, ms: 1500, gain: 0.9, damp: 0.35 }); thump(c, 150, 60, 160, 0.9); c.many(9, 420, at => c.ring({ at, base: c.near(3300, 0.35), set: GLASS, ms: 200, gain: 0.22 }), 10); } },
  'chandelier-snap': { ms: 480, level: -13, takes: 3, make: c => { c.hiss({ from: 700, to: 2600, ms: 90, attack: 40, q: 1.4, gain: 0.5 }).ring({ at: 62, base: c.near(430, 0.08), set: WOOD, ms: 130, gain: 1.3 }).ring({ at: 62, base: c.near(1450, 0.08), set: PIPE, ms: 110, gain: 0.5 }).hiss({ at: 62, from: 2700, ms: 30, attack: 0.3, gain: 1 }); thump(c, 210, 80, 100, 1, 62); c.drive(1.9); } },
  'chandelier-fling': { ms: 620, level: -16, takes: 2, make: c => { swish(c, 480, 2000, 230); c.many(9, 230, at => c.ring({ at, base: c.near(2900, 0.35), set: GLASS, ms: 220, gain: 0.35 }), 50, 1); } },
  'chandelier-climb': { ms: 760, level: -19, takes: 2, make: c => { for (let i = 0; i < 12; i++) c.ring({ at: i * 34, base: c.near(560 + i * 34, 0.1), set: WOOD, ms: 48, gain: 0.7 }).hiss({ at: i * 34, from: 3300, ms: 9, gain: 0.3 }); swish(c, 420, 1500, 300); } },
  'chandelier-slip': { ms: 900, level: -15, takes: 2, make: c => { squeak(c, 640, 1250, 260); for (let i = 0; i < 6; i++) c.ring({ at: i * 37, base: c.near(1300, 0.2), set: PIPE, ms: 110, gain: 0.5 }); c.many(12, 460, at => c.ring({ at, base: c.near(3000, 0.4), set: GLASS, ms: 230, gain: 0.25 }), 0, 1.2); } },
  'chandelier-angry': { ms: 1900, level: -13, make: c => { clicks(c, 30, 760, 0); c.throat({ from: 70, to: 150, ms: 420, hold: 620, attack: 120, mouth: [520, 1500, 3000], then: [900, 2100, 3400], breath: 0.8, rough: 0.75, grain: 36 }); c.many(26, 1100, at => c.ring({ at, base: c.near(2700, 0.45), set: GLASS, ms: 330, gain: 0.26 }), 60, 1); c.drive(1.4); } },
  'chandelier-die': { ms: 3600, level: -8.5, make: c => { for (const [at, big] of [[0, 1], [260, 0.7], [430, 0.9]]) { thump(c, 140, 36, 520 * big, 1.3 * big, at); metal(c, 190 / big, 900, 0.7 * big, at); c.hiss({ at, kind: 'low', from: 4200, to: 220, ms: 420, attack: 0.5, gain: 0.8 * big }); } c.drive(2.3); c.many(60, 1500, (at, i) => c.ring({ at, base: c.near(3000, 0.6), set: GLASS, ms: 160 + i * 5, gain: 0.26 }), 20, 1.6).ring({ base: 233, set: BELL, ms: 3000, gain: 0.5 }); } },
  /** Out of its shell. */
  'chandelier-out': { ms: 520, level: -19, make: c => { c.tone({ from: 190, to: 760, ms: 70, glide: 60, gain: 1.2 }); thump(c, 260, 120, 70, 0.7, 30); squeak(c, 900, 1500, 150, 130); } },
  'chandelier-flee': { ms: 2400, level: -23, make: c => { for (let i = 0, at = 0; at < 2000; i++, at += 47) c.ring({ at, base: c.near(i % 2 ? 980 : 760, 0.12), set: WOOD, ms: 40, gain: 0.8 * Math.max(0.25, 1 - at / 2400) }); squeak(c, 1100, 1700, 130, 40); squeak(c, 1000, 1500, 110, 330); } },
  whirl: { ms: 1100, level: -20, loop: 300, make: c => { for (let i = 0; i < 4; i++) c.hiss({ at: i * 275, from: 520, to: 1300, ms: 190, glide: 130, attack: 110, q: 1.5, gain: 0.9 }).ring({ at: i * 275 + 60, base: c.near(3200, 0.08), set: GLASS, ms: 260, gain: 0.25 }).ring({ at: i * 275, base: c.near(390, 0.02), set: BELL, ms: 420, gain: 0.16 }); c.hiss({ from: 260, ms: 9e5, q: 0.8, gain: 0.5, rough: 0.7, grain: 14 }); } },

  // --- the begonias: clay, roots and too many mouths --------------------------------------
  'begonia-crack': { ms: 1500, level: -14, make: c => { metal(c, 240, 420, 0.8); metal(c, 180, 700, 0.8, 190); c.hiss({ at: 60, from: 700, to: 1500, ms: 260, hold: 120, attack: 60, q: 6, rough: 0.9, grain: 34, gain: 0.7 }); clay(c, 620, 1, 330); debris(c, 16, 700, 1600, 0.4, 100); c.drive(1.6); } },
  'begonia-pot': { ms: 1500, level: -9, make: c => { thump(c, 140, 36, 480, 1.4); clay(c, 300, 1.6); clay(c, 470, 1, 34); c.hiss({ kind: 'low', from: 2400, to: 190, ms: 300, glide: 140, attack: 0.5, gain: 0.9 }); c.drive(2.6); debris(c, 24, 720, 1500, 0.4, 40); c.many(7, 520, at => clay(c, c.near(800, 0.4), 0.25, at), 60); } },
  'begonia-clay': { ms: 320, level: -17, takes: 4, make: c => { clay(c, c.near(560, 0.1), 1); thump(c, 190, 95, 70, 0.7); c.hiss({ from: 2300, ms: 24, attack: 0.3, gain: 0.5 }); } },
  /** Something moves under the floor. */
  'begonia-tell': { ms: 980, level: -17, takes: 2, make: c => { c.throat({ from: 38, to: 71, ms: 260, hold: 460, attack: 200, mouth: [240, 620, 1700], then: [420, 1000, 2300], breath: 0.6, rough: 0.8, grain: 13 }).hiss({ from: 180, to: 420, ms: 260, hold: 460, attack: 200, q: 1.2, rough: 0.9, grain: 22, gain: 0.8 }); debris(c, 12, 760, 900, 0.35, 60); } },
  'begonia-rouse': { ms: 1300, level: -19, make: c => { c.hiss({ from: 480, to: 1500, ms: 420, hold: 320, attack: 260, q: 1.6, rough: 0.8, grain: 44 }); c.many(18, 800, at => { const f = c.near(300, 0.4) + at * 0.35; c.tone({ at, from: f, to: f * 1.6, ms: 46, attack: 5, gain: 0.35 }); }, 60, 0.8); } },
  /** The great blossom opens. It would be lovely, if one did not know it. */
  'begonia-open': { ms: 2600, level: -18, make: c => { c.hiss({ from: 700, to: 2300, ms: 700, hold: 160, attack: 420, q: 1.4, gain: 0.35 }); notes(c, 'choir', [['D4', 0, 0.5], ['F#4', 160, 0.5], ['A4', 320, 0.5], ['C#5', 480, 0.6]], 1.6); notes(c, 'kalimba', [['A4', 220, 0.4], ['C#5', 330, 0.4], ['F#5', 440, 0.4], ['G#5', 560, 0.5]]); } },
  'begonia-angry': { ms: 2100, level: -11, make: c => { c.throat({ from: 48, to: 104, ms: 560, hold: 760, attack: 140, mouth: [300, 760, 2000], then: [700, 1400, 2700], breath: 0.6, rough: 0.75, grain: 17, gain: 1.4 }).throat({ at: 160, from: 146, to: 262, ms: 460, hold: 560, attack: 160, mouth: [600, 1500, 2800], breath: 0.8, rough: 0.6, grain: 29, gain: 0.6 }).hiss({ from: 900, to: 2300, ms: 560, hold: 660, attack: 200, rough: 0.8, grain: 50, gain: 0.5 }); c.drive(1.9); } },
  'begonia-die': { ms: 4200, level: -9.5, make: c => { c.throat({ from: 122, to: 33, ms: 1500, hold: 500, attack: 60, glide: 1900, mouth: [720, 1400, 2700], then: [240, 620, 1800], breath: 0.7, rough: 0.7, grain: 15, gain: 1.4 }).throat({ at: 120, from: 330, to: 74, ms: 1100, hold: 240, attack: 60, glide: 1300, mouth: [800, 1700, 2900], then: [300, 800, 2100], breath: 0.8, rough: 0.6, grain: 24, gain: 0.7 }); thump(c, 120, 34, 620, 1.1, 900); c.drive(1.9); c.hiss({ at: 700, from: 2600, to: 900, ms: 1700, hold: 300, attack: 500, q: 0.6, rough: 0.8, grain: 46, gain: 0.4 }); debris(c, 16, 1300, 1200, 0.25, 900); } },
  'bud-grow': { ms: 900, level: -24, takes: 3, make: c => { c.tone({ from: c.near(130), to: 430, ms: 300, hold: 340, attack: 60, glide: 640, shiver: [13, 1.1] }).hiss({ from: 700, to: 1900, ms: 260, hold: 340, attack: 80, q: 3, rough: 0.9, grain: 36, gain: 0.6 }); } },
  'bud-tell': { ms: 520, level: -20, takes: 4, make: c => { c.throat({ from: c.near(150), to: 290, ms: 140, hold: 240, attack: 120, mouth: [420, 1200, 2600], then: [900, 1900, 3100], breath: 0.9, rough: 0.7, grain: 41 }); } },
  'bud-bite': { ms: 420, level: -17, takes: 3, make: c => { swish(c, 500, c.near(1900), 210); c.throat({ from: c.near(310), to: 170, ms: 130, hold: 40, attack: 8, mouth: [900, 1700, 2900], then: [500, 1200, 2600], breath: 0.9, rough: 0.6, grain: 52, gain: 0.7 }); } },
  'bud-snap': { ms: 360, level: -15, takes: 4, make: c => { c.ring({ base: c.near(690, 0.12), set: WOOD, ms: 70, gain: 1.2 }).ring({ at: 5, base: c.near(980, 0.12), set: WOOD, ms: 50, gain: 0.7 }).hiss({ from: 1700, to: 600, ms: 60, attack: 0.5, gain: 0.8 }); thump(c, 230, 90, 90, 1); c.drive(1.6); } },
  'bud-die': { ms: 900, level: -16, takes: 3, make: c => { c.throat({ from: c.near(520), to: 96, ms: 360, hold: 60, attack: 8, mouth: [900, 1900, 3100], then: [340, 900, 2400], breath: 0.9, rough: 0.6, grain: 27 }).hiss({ from: 1400, to: 380, ms: 190, q: 1.8, rough: 0.6, grain: 80, attack: 1, gain: 0.9 }); thump(c, 170, 60, 130, 0.7, 260); } },
  'root-crack': { ms: 720, level: -23, takes: 3, make: c => { c.hiss({ from: c.near(330), to: 700, ms: 200, hold: 320, attack: 120, q: 2, rough: 0.95, grain: 28 }); debris(c, 13, 560, 1300, 0.6, 20); } },
  'root-burst': { ms: 620, level: -14.5, takes: 3, make: c => { thump(c, c.near(165), 50, 210, 1.3); c.hiss({ from: 520, to: 1700, ms: 110, attack: 2, q: 0.9, gain: 1 }).ring({ base: c.near(240, 0.1), set: WOOD, ms: 130, gain: 0.8 }); c.drive(2); debris(c, 12, 420, 1300, 0.45, 20); } },

  // --- the world ----------------------------------------------------------------------
  crate: { ms: 560, level: -16, takes: 4, make: c => { c.many(7, 120, at => c.ring({ at, base: c.near(430, 0.5), set: WOOD, ms: c.near(95, 0.4), gain: 0.7 })); c.hiss({ from: 2100, to: 700, ms: 130, q: 0.7, attack: 0.5, gain: 0.8 }); thump(c, 170, 70, 120, 1); c.drive(1.5); debris(c, 7, 260, 1900, 0.3, 60); } },
  scrap: { ms: 340, level: -26, takes: 4, make: c => { c.ring({ base: c.near(3000, 0.06), set: PIPE, ms: 190, gain: 0.6 }).ring({ at: 38, base: c.near(3900, 0.06), set: PIPE, ms: 210, gain: 0.7 }); } },
  hoard: { ms: 900, level: -21, takes: 2, make: c => { c.many(9, 360, at => c.ring({ at, base: c.near(2900, 0.3), set: PIPE, ms: 230, gain: 0.5 }), 0, 1); metal(c, 520, 200, 0.3); } },
  stone: { ms: 520, level: -16, takes: 3, make: c => { thump(c, 160, 62, 120, 1.2); c.hiss({ from: 1300, to: 420, ms: 120, q: 0.7, attack: 0.5, gain: 1 }); c.drive(1.6); debris(c, 9, 280, 1500, 0.45, 30); } },
  collapse: { ms: 2300, level: -10.5, make: c => { thump(c, 130, 34, 620, 1.3); c.hiss({ kind: 'low', from: 2600, to: 170, ms: 1500, glide: 900, attack: 2, gain: 1, rough: 0.5, grain: 19 }); c.drive(2.2); c.many(16, 1100, at => { const f = c.near(110, 0.3); thump(c, f, f * 0.6, 90, 0.5, at); }, 60, 1.3); debris(c, 34, 1500, 1200, 0.45, 60); } },
  shutter: { ms: 1300, level: -11.5, make: c => { c.many(12, 170, at => metal(c, 420, 90, 0.4, at), 0, 1); metal(c, 175, 820, 1, 165); thump(c, 135, 40, 320, 1.4, 165); c.hiss({ at: 165, from: 1900, to: 500, ms: 170, attack: 0.5, gain: 0.8 }); c.drive(2.2); } },
  chain: { ms: 1100, level: -18, make: c => { for (let i = 0; i < 17; i++) c.ring({ at: i * 31 + c.rnd() * 8, base: c.near(2100, 0.2), set: PIPE, ms: 80, gain: 0.5 }); c.tone({ from: 62, to: 92, ms: 200, hold: 440, attack: 40, shape: 'saw', gain: 0.35 }); metal(c, 230, 420, 0.7, 560); thump(c, 110, 50, 160, 0.8, 560); } },
  crumble: { ms: 620, level: -23, takes: 2, make: c => { c.hiss({ from: 560, to: 900, ms: 180, hold: 240, attack: 40, q: 3, rough: 0.95, grain: 30 }); debris(c, 14, 480, 1500, 0.5, 0); } },
  fall: { ms: 900, level: -22, takes: 2, make: c => { c.hiss({ from: 900, to: 260, ms: 420, attack: 60, q: 1, gain: 0.6 }); c.many(5, 300, at => c.ring({ at, base: c.near(300, 0.4), set: WOOD, ms: 90, gain: 0.5 })); debris(c, 12, 640, 1300, 0.4, 60); } },
  thud: { ms: 1100, level: -15, takes: 2, make: c => { thump(c, 92, 33, 620, 1.5); c.hiss({ kind: 'low', from: 1100, to: 130, ms: 420, attack: 3, gain: 0.9 }); metal(c, 230, 460, 0.45, 20); c.drive(2.8); } },
  clunk: { ms: 420, level: -25, takes: 2, make: c => { metal(c, 260, 190, 0.8); thump(c, 120, 70, 90, 0.9); } },
  steam: { ms: 1500, level: -24, loop: 400, make: c => { c.hiss({ kind: 'high', from: 2600, ms: 9e5, gain: 0.7 }).hiss({ from: 900, ms: 9e5, q: 0.7, gain: 0.5, rough: 0.4, grain: 50 }); } },
  arc: { ms: 1300, level: -24, loop: 350, make: c => { c.tone({ from: 100, ms: 9e5, shape: 'saw', gain: 0.5 }).hiss({ from: 3600, ms: 9e5, q: 0.6, gain: 0.9, rough: 1, grain: 200 }); c.many(26, 1250, at => c.hiss({ at, from: c.near(5200, 0.3), ms: 16, q: 0.6, gain: 1.1 }), 0, 1); c.through('high', 300); } },
  fire: { ms: 2600, level: -28, loop: 500, make: c => { c.hiss({ kind: 'low', from: 520, ms: 9e5, gain: 0.55, rough: 0.6, grain: 9 }).hiss({ from: 1500, ms: 9e5, q: 0.6, gain: 0.16, rough: 0.8, grain: 30 }); c.many(38, 2550, at => c.hiss({ at, from: c.near(2700, 0.6), ms: c.near(12, 0.6), q: 1.3, gain: 1.3 * c.rnd() ** 2 }), 0, 1); } },
  winch: { ms: 1500, level: -30, loop: 400, make: c => { c.tone({ from: 71, ms: 9e5, shape: 'saw', gain: 0.7, shiver: [3, 0.1] }).tone({ from: 143, ms: 9e5, shape: 'saw', gain: 0.35 }); for (let i = 0; i < 15; i++) c.ring({ at: i * 100, base: c.near(900, 0.1), set: PIPE, ms: 40, gain: 0.35 }); c.through('low', 2600); } },
  rotor: { ms: 1300, level: -30, loop: 350, make: c => { for (let at = 0; at < 1300; at += 25.5) c.hiss({ at, from: c.near(820, 0.06), ms: 24, attack: 6, q: 1, gain: 0.9 }); c.tone({ from: 236, ms: 9e5, shape: 'saw', gain: 0.22, shiver: [4, 0.15] }); c.through('low', 3000); } },

  // --- finds and menus -------------------------------------------------------------------
  /** A camp: a major chord, after all that minor. */
  camp: { ms: 4200, level: -20, make: c => { notes(c, 'guitar', [['D3', 0, 0.6], ['A3', 95, 0.55], ['D4', 190, 0.6], ['F#4', 285, 0.65], ['A4', 390, 0.7], ['D5', 700, 0.5]], 5); c.hiss({ kind: 'low', from: 300, to: 1100, ms: 700, attack: 140, gain: 0.05 }); } },
  rested: { ms: 2600, level: -23, make: c => notes(c, 'guitar', [['A3', 0, 0.5], ['D4', 85, 0.5], ['F#4', 170, 0.6]], 4) },
  secret: { ms: 3000, level: -21, make: c => { notes(c, 'kalimba', [['A4', 0], ['D5', 120], ['E5', 240], ['G#5', 360], ['A5', 480], ['E6', 640, 0.5]]); notes(c, 'bell', [['A5', 480, 0.25]]); } },
  found: { ms: 3400, level: -17, make: c => { notes(c, 'guitar', [['D2', 0, 0.9], ['A2', 25, 0.9], ['D3', 50, 0.9], ['F3', 75, 0.9], ['A3', 100, 0.9], ['D4', 125, 1], ['E4', 520, 0.8], ['F4', 700, 0.9], ['A4', 880, 1]], 4); thump(c, 95, 42, 520, 0.5); metal(c, 420, 620, 0.12, 0); } },
  paper: { ms: 420, level: -29, takes: 3, make: c => { c.many(4, 200, at => c.hiss({ at, from: c.near(4200, 0.35), to: 2600, ms: 70, attack: 14, q: 0.8, rough: 0.85, grain: 110, gain: 0.8 }), 0, 1); } },
  victory: { ms: 4600, level: -17, make: c => { notes(c, 'guitar', [['D3', 0, 0.8], ['A3', 20, 0.8], ['D4', 40, 0.8], ['E4', 330, 0.7], ['F4', 500, 0.8], ['A4', 830, 0.9], ['D3', 830, 0.7], ['F3', 850, 0.7]], 5); thump(c, 82, 46, 620, 0.8); thump(c, 82, 40, 900, 1, 830); } },
  drums: { ms: 2300, level: -13, make: c => { for (const [at, g] of [[0, 1], [330, 0.6], [495, 0.75], [660, 1.2]]) { c.ring({ at, base: 78, set: SKIN, ms: 760, gain: g, damp: 1, tilt: 0.3 }).ring({ at, base: 340, set: WOOD, ms: 120, gain: 0.6 * g }); thump(c, 135, 64, 260, g, at); c.hiss({ at, from: 950, to: 480, ms: 100, gain: g }); } c.drive(2.6); } },
  pick: { ms: 70, level: -33, takes: 2, make: c => { c.ring({ base: c.near(1150, 0.03), set: WOOD, ms: 40, gain: 1 }); } },
  ok: { ms: 240, level: -28, make: c => { c.ring({ base: 780, set: WOOD, ms: 60 }).ring({ at: 55, base: 1170, set: WOOD, ms: 90 }); } },
  no: { ms: 320, level: -25, make: c => { for (const at of [0, 105]) c.tone({ at, from: 196, to: 174, ms: 80, hold: 34, attack: 4, shape: 'square' }); c.through('low', 1700); } },
  build: { ms: 2600, level: -17, make: c => { for (const [at, g] of [[0, 0.8], [230, 1]]) { c.ring({ at, base: 1240, set: PIPE, ms: 420, gain: g, damp: 0.5 }); thump(c, 180, 80, 70, g, at); c.hiss({ at, from: 3300, ms: 28, gain: 0.7 * g, attack: 0.3 }); } notes(c, 'guitar', [['D4', 470, 0.7], ['F#4', 540, 0.7], ['A4', 610, 0.8], ['D5', 680, 0.9]], 3); } },
  radio: { ms: 460, level: -25, takes: 2, make: c => { c.hiss({ from: 1900, ms: 110, hold: 190, attack: 5, q: 0.8, rough: 0.9, grain: 90 }).tone({ at: 40, from: 2350, to: 1500, ms: 70, hold: 30, gain: 0.35 }).hiss({ at: 330, from: 2600, ms: 30, gain: 0.9 }); } },
  ...Object.fromEntries(([['a', A], ['e', E], ['i', I], ['o', O], ['u', U]] as [string, number[]][]).map(([v, mouth]) => [`say-${v}`, { ms: 170, level: -24, takes: 3, make: (c, take) => { c.throat({ from: 208 + take * 16, to: 186 + take * 13, ms: 62, hold: 44, attack: 13, mouth, breath: 0.16 }).hiss({ from: 2100, ms: 50, hold: 50, gain: 0.03 }); c.through('high', 480).through('low', 2700, 1.1).drive(2.4); } } satisfies Recipe])) as Record<`say-${'a' | 'e' | 'i' | 'o' | 'u'}`, Recipe>,

  // --- far away, now and then: see air.ts -------------------------------------------------
  drip: { ms: 420, level: -26, takes: 5, make: c => { const f = c.near(1250, 0.35); c.tone({ from: f, to: f * 1.55, ms: 90, glide: 40, attack: 2 }).hiss({ from: 5200, ms: 8, gain: 0.25 }); c.tone({ at: c.near(95), from: f * 1.3, to: f * 1.8, ms: 45, gain: 0.25 }); } },
  trickle: { ms: 2600, level: -32, loop: 600, make: c => { c.many(150, 2600, at => { const f = c.near(1100, 0.65); c.tone({ at, from: f, to: f * 1.5, ms: c.near(26, 0.4), attack: 3, gain: 0.4 * c.rnd() }); }, 0, 1).hiss({ from: 1900, ms: 9e5, q: 0.6, gain: 0.06, rough: 0.5, grain: 30 }); } },
  groan: { ms: 3000, level: -26, takes: 3, make: c => { const f = c.near(74, 0.3); c.tone({ from: f, to: f * c.near(1.25, 0.3), ms: 900, hold: 1100, attack: 700, glide: 2200, shape: 'saw', shiver: [1.3, 0.8] }).hiss({ from: 520, to: 700, ms: 800, hold: 900, attack: 700, q: 7, rough: 0.8, grain: 26, gain: 0.5 }); c.through('band', 420, 0.9); } },
  creak: { ms: 1300, level: -29, takes: 4, make: c => { const f = c.near(620, 0.35); for (let at = 0, i = 0; at < 760; i++, at += 26 + 20 * Math.abs(Math.sin(i * 0.23)) + c.rnd() * 6) c.ring({ at, base: f * (1 + at / 2600), set: WOOD, ms: 46, gain: 0.4 + 0.4 * Math.sin(Math.PI * at / 760) }); } },
  rattle: { ms: 1500, level: -29, takes: 3, make: c => { c.many(17, 900, at => metal(c, c.near(560, 0.25), 130, 0.5 * c.rnd(), at), 0, 1); } },
  crow: { ms: 1500, level: -30, takes: 3, make: c => { const n = 2 + Math.floor(c.rnd() * 2); for (let i = 0; i < n; i++) c.throat({ at: i * c.near(360, 0.1), from: c.near(560, 0.05), to: 430, ms: 110, hold: 130, attack: 20, mouth: [1250, 1900, 3100], then: [950, 1600, 2900], breath: 0.7, rough: 0.55, grain: 74 }); } },
  thunder: { ms: 5200, level: -24, takes: 2, make: c => { for (let i = 0; i < 6; i++) c.hiss({ at: i * c.near(420, 0.5), kind: 'low', from: c.near(210, 0.4), to: 90, ms: 1900, attack: 260, gain: 0.5 + 0.5 * c.rnd(), rough: 0.5, grain: 7 }); } },
  twang: { ms: 3400, level: -31, takes: 3, make: c => { const f = c.near(118, 0.3); c.tone({ from: f * 7, to: f, ms: 1500, glide: 130, fm: 2.4, ratio: 3.13 }).ring({ base: f * 2, set: [1, 2.02, 3.05, 4.1, 5.2, 6.3], ms: 2300, gain: 0.4, damp: 0.3 }); } },
  cricket: { ms: 1500, level: -36, takes: 3, make: c => { const f = c.near(4300, 0.12), n = 3 + Math.floor(c.rnd() * 3); for (let i = 0; i < n; i++) for (let k = 0; k < 3; k++) c.tone({ at: i * 230 + k * 34, from: f, ms: 26, attack: 8, gain: 0.6 }); } },
  tinkle: { ms: 1600, level: -32, takes: 3, make: c => { c.many(5, 500, at => c.ring({ at, base: c.near(2900, 0.4), set: GLASS, ms: 420, gain: 0.4 }), 0, 1.3); } },
  clang: { ms: 2600, level: -29, takes: 3, make: c => { metal(c, c.near(190, 0.4), 1500, 0.9); c.ring({ base: c.near(520, 0.3), set: PIPE, ms: 1100, gain: 0.5 }); thump(c, 110, 60, 160, 0.5); c.through('low', 2200); } },
  leaves: { ms: 1800, level: -33, takes: 3, make: c => { c.hiss({ from: 3400, to: 2700, ms: 500, hold: 420, attack: 420, q: 0.6, rough: 0.75, grain: 42 }); } },

  // --- drums for the music ------------------------------------------------------------------
  'd-kick': { ms: 420, level: -14, make: c => { thump(c, 185, 50, 280, 1.4); c.hiss({ from: 1500, to: 700, ms: 36, attack: 0.3, gain: 0.75 }).ring({ base: 190, set: [1, 2.1, 3.3], ms: 110, gain: 0.5 }); c.drive(2.6); } },
  'd-taiko': { ms: 1300, level: -13, takes: 3, make: c => { c.ring({ base: c.near(76, 0.02), set: SKIN, ms: 900, gain: 1, damp: 1, tilt: 0.3 }); thump(c, 140, 70, 280, 1); c.ring({ base: c.near(330, 0.03), set: WOOD, ms: 120, gain: 0.6 }).hiss({ from: 900, to: 480, ms: 95, q: 0.7, attack: 0.5, gain: 1.1 }); c.drive(2.6); } },
  'd-tom': { ms: 800, level: -15, takes: 3, make: c => { c.ring({ base: c.near(140, 0.02), set: SKIN, ms: 460, gain: 1, damp: 0.8, tilt: 0.25 }); thump(c, 240, 130, 150, 0.8); c.hiss({ from: 1300, to: 700, ms: 60, attack: 0.5, gain: 0.8 }); c.drive(2); } },
  /** An oil drum. */
  'd-barrel': { ms: 900, level: -16, takes: 3, make: c => { c.ring({ base: c.near(168, 0.03), set: [1, 1.48, 2.06, 2.71, 3.4, 4.2, 5.3], ms: 520, gain: 1, damp: 0.6, tilt: 0.45 }); thump(c, 200, 120, 90, 0.6); c.hiss({ from: 1700, ms: 30, attack: 0.3, gain: 0.5 }); } },
  /** A sheet of metal, where others have a snare. */
  'd-sheet': { ms: 620, level: -16, takes: 3, make: c => { metal(c, 390, 240, 0.8); c.hiss({ from: 2300, to: 1700, ms: 150, q: 0.6, attack: 0.5, gain: 0.9 }); thump(c, 230, 150, 80, 0.7); c.drive(1.4); } },
  'd-pipe': { ms: 700, level: -21, takes: 3, make: c => { c.ring({ base: c.near(1120, 0.03), set: PIPE, ms: 430, gain: 0.8, damp: 0.8 }).hiss({ from: 3300, ms: 14, gain: 0.35 }); } },
  'd-tick': { ms: 90, level: -27, takes: 3, make: c => { c.ring({ base: c.near(2500, 0.05), set: WOOD, ms: 40, gain: 0.8 }).hiss({ from: 5200, ms: 9, gain: 0.4 }); } },
  'd-shake': { ms: 160, level: -26, takes: 4, make: c => { c.hiss({ from: c.near(6200, 0.05), ms: 62, attack: 16, q: 0.9 }); } },
  'd-brush': { ms: 260, level: -25, takes: 3, make: c => { c.hiss({ from: 2900, ms: 120, attack: 18, q: 0.6 }); } },
  /** A wheel over the joint between two rails. */
  'd-rail': { ms: 300, level: -21, takes: 3, make: c => { c.ring({ base: c.near(560, 0.04), set: PLATE, ms: 90, gain: 0.6, damp: 0.5 }).ring({ base: 230, set: WOOD, ms: 80, gain: 0.7 }); thump(c, 120, 80, 70, 0.7); } },
  'd-hand': { ms: 420, level: -18, takes: 3, make: c => { c.ring({ base: c.near(215, 0.02), set: SKIN, ms: 260, gain: 1, damp: 1, tilt: 0.3 }); thump(c, 280, 210, 100, 0.6); c.hiss({ from: 1100, ms: 36, gain: 0.6 }); c.drive(1.6); } },
  'd-slap': { ms: 260, level: -19, takes: 3, make: c => { c.ring({ base: c.near(355, 0.03), set: SKIN, ms: 90, gain: 0.8 }).hiss({ from: 1900, ms: 48, q: 0.8, attack: 0.3, gain: 0.9 }); } },
  'd-block': { ms: 200, level: -22, takes: 3, make: c => { c.ring({ base: c.near(860, 0.03), set: WOOD, ms: 85, gain: 1 }); } },
  'd-crash': { ms: 2600, level: -18, make: c => { metal(c, 330, 1900, 0.7); metal(c, 610, 1500, 0.6); c.hiss({ kind: 'high', from: 3800, ms: 1300, attack: 1, gain: 0.5 }); } },
  'd-deep': { ms: 2600, level: -14, make: c => { thump(c, 100, 39, 1500, 1.3); c.hiss({ kind: 'low', from: 900, to: 110, ms: 900, attack: 4, gain: 0.8 }); metal(c, 240, 700, 0.25); c.drive(3); } },
} satisfies Record<string, Recipe>;
export type ClipId = keyof typeof CLIPS;

/** Make one take of an effect. */
export function makeClip(id: ClipId, take = 0) {
  const { ms, level, loop, make }: Recipe = CLIPS[id];
  let seed = 7 + take * 7919;
  for (const letter of id) seed = (seed * 31 + letter.charCodeAt(0)) | 0;
  const c = new Clip(ms, seed);
  make(c, take);
  return c.done(level, loop);
}
const made = new Map<string, Float32Array>();
/** The same, but it is made only once. For those who play it themselves. */
export function sample(id: ClipId, take: number) {
  const key = id + take;
  let d = made.get(key);
  if (!d) made.set(key, d = makeClip(id, take));
  return d;
}
export const takes = (id: ClipId) => (CLIPS[id] as Recipe).takes ?? 1;
export const loops = (id: ClipId) => !!(CLIPS[id] as Recipe).loop;
