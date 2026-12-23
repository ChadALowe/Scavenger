// What a place sounds like when nothing happens: wind and hum without end, and now and then something further away.
import { Filter, Room, TAU, db, dice, type Dice } from './dsp';
import { Played, type Voice } from './voices';
import { RATE } from './clip';
import { sample, takes, type ClipId } from './clips';

interface Bed {
  /** Noise around this pitch, in Hz. */ at: number; q?: number; kind?: 'low' | 'band' | 'high';
  /** Decibels, and by how many it swells and sinks. */ gain: number; sway: number;
  /** Octaves its pitch goes up when it swells. */ bend: number;
  /** Seconds from one gust to the next. */ every: number;
}
export interface Place {
  beds: Bed[];
  /** Tones that never stop: pitch and decibels. */ hum?: [hz: number, gain: number][];
  /** Effects that run in a circle: decibels. */ loops?: [id: ClipId, gain: number][];
  /** Heard now and then: seconds between two of them, decibels. */ shots: [id: ClipId, from: number, to: number, gain: number][];
  /** Seconds, size and dullness of the room, and how much of it is heard of the hero's own noises. */ room: [number, number, number]; echo: number;
}

/** Whether they are inside or outside, dry or wet, and what is loose. */
export const PLACES = {
  metro: {
    beds: [{ at: 95, kind: 'low', gain: -27, sway: 3, bend: 0.2, every: 9 }, { at: 420, q: 0.5, gain: -39, sway: 6, bend: 0.5, every: 7 }],
    hum: [[100, -45], [200, -50], [300, -57]], loops: [['trickle', -10]],
    shots: [['drip', 0.9, 4.2, -7], ['drip', 3, 11, -2], ['groan', 22, 55, -7], ['rattle', 30, 70, -8], ['clang', 40, 90, -10]],
    room: [2.4, 1.2, 3400], echo: 0.34,
  },
  street: {
    beds: [{ at: 210, q: 0.5, gain: -31, sway: 7, bend: 0.7, every: 5 }, { at: 760, q: 0.8, gain: -40, sway: 9, bend: 0.9, every: 4 }, { at: 3600, q: 0.5, gain: -50, sway: 9, bend: 0.4, every: 6 }],
    shots: [['crow', 11, 32, -6], ['creak', 14, 38, -8], ['rattle', 18, 45, -7], ['clang', 35, 80, -11]],
    room: [1.3, 1, 3600], echo: 0.1,
  },
  hotel: {
    beds: [{ at: 260, q: 0.6, gain: -36, sway: 8, bend: 0.6, every: 6 }, { at: 90, kind: 'low', gain: -33, sway: 3, bend: 0.2, every: 8 }, { at: 1500, q: 4, gain: -52, sway: 11, bend: 0.35, every: 5 }],
    shots: [['creak', 5, 15, -5], ['groan', 26, 60, -11], ['tinkle', 13, 36, -5], ['drip', 6, 18, -8], ['thud', 40, 95, -24]],
    room: [1.7, 0.9, 3200], echo: 0.22,
  },
  line: {
    beds: [{ at: 330, q: 0.6, gain: -30, sway: 8, bend: 0.8, every: 4 }, { at: 980, q: 1.6, gain: -39, sway: 11, bend: 0.8, every: 3.4 }, { at: 120, kind: 'low', gain: -31, sway: 5, bend: 0.4, every: 5 }],
    shots: [['twang', 8, 22, -4], ['creak', 10, 28, -7], ['rattle', 14, 40, -6], ['crow', 24, 60, -10]],
    room: [1.6, 1.1, 4200], echo: 0.08,
  },
  glass: {
    beds: [{ at: 170, kind: 'low', gain: -35, sway: 3, bend: 0.2, every: 9 }, { at: 5200, q: 0.8, gain: -53, sway: 5, bend: 0.2, every: 7 }],
    hum: [[120, -52], [240, -58]], loops: [['trickle', -6]],
    shots: [['cricket', 1.6, 6, -3], ['cricket', 4, 12, -8], ['drip', 2.2, 8, -5], ['leaves', 5, 14, -2], ['tinkle', 20, 50, -7], ['creak', 20, 55, -12]],
    room: [1.9, 1.05, 4600], echo: 0.2,
  },
  scrapyard: {
    beds: [{ at: 180, q: 0.5, gain: -30, sway: 7, bend: 0.6, every: 6 }, { at: 640, q: 1.2, gain: -42, sway: 9, bend: 0.8, every: 5 }],
    hum: [[55, -40], [82.4, -48]],
    shots: [['clang', 7, 20, -5], ['groan', 14, 38, -4], ['creak', 9, 26, -7], ['thunder', 24, 70, 0], ['rattle', 20, 50, -7]],
    room: [1.5, 1.2, 3000], echo: 0.14,
  },
} satisfies Record<string, Place>;
export type PlaceId = keyof typeof PLACES;

/** Chance that changes slowly: from 0 to 1 and back, with a new place to go every `every` seconds. */
class Drift {
  private a: number; private b: number; private t: number; private readonly every: number; private readonly rnd: Dice;
  constructor(every: number, rnd: Dice) { this.every = every; this.rnd = rnd; this.a = rnd(); this.b = rnd(); this.t = rnd(); }
  /** `s` seconds later. */
  step(s: number) {
    this.t += s / this.every;
    while (this.t >= 1) { this.t -= 0.6 + this.rnd() * 0.4; this.a = this.b; this.b = this.rnd(); if (this.t < 0) this.t = 0; }
    return this.a + (this.b - this.a) * (0.5 - 0.5 * Math.cos(Math.PI * this.t));
  }
}
const EVERY = 64;
class Wind {
  private readonly bed: Bed; private readonly rate: number; private readonly rnd: Dice; private readonly sides: { f: Filter; gust: Drift; g: number; to: number }[]; private readonly gust: Drift;
  private t = 0;
  constructor(bed: Bed, rate: number, rnd: Dice) {
    this.bed = bed; this.rate = rate; this.rnd = rnd; this.gust = new Drift(bed.every, rnd);
    this.sides = [0, 1].map(() => ({ f: new Filter(), gust: new Drift(bed.every * 0.7, rnd), g: 0, to: 0 }));
  }
  run(out: Float32Array[], n: number) {
    const { bed: { at, q = 0.7, kind = 'band', gain, sway, bend }, rate, rnd, sides } = this;
    for (let i = 0; i < n; i++, this.t++) {
      if (!(this.t % EVERY)) {
        const s = EVERY / rate, all = this.gust.step(s);
        for (const x of sides) {
          const k = (all * 0.7 + x.gust.step(s) * 0.3) * 2 - 1, f = at * 2 ** (bend * k), wide = kind === 'band' ? 1.57 * f / q : kind === 'low' ? 1.11 * f : rate / 2 - f;
          x.f.set(f, q, rate); x.g = x.to; x.to = db(gain + sway * k) * 0.62 * Math.sqrt(rate / 2 / Math.min(wide, rate / 2));
        }
      }
      const part = (this.t % EVERY) / EVERY;
      for (let k = 0; k < 2; k++) { const x = sides[k]; x.f.run(rnd() * 2 - 1); out[k][i] += x.f[kind] * (x.g + (x.to - x.g) * part); }
    }
  }
}
/** Goes round and round without a seam. */
class Circle {
  private readonly d: Float32Array; private readonly gain: number; private readonly step: number; private t = 0;
  constructor(d: Float32Array, gain: number, step: number) { this.d = d; this.gain = gain; this.step = step; }
  run(out: Float32Array[], n: number) {
    const { d, gain, step } = this, size = d.length, half = size >> 1;
    for (let i = 0; i < n; i++) { const j = this.t | 0, p = this.t - j, at = (k: number) => d[(j + k) % size] * (1 - p) + d[(j + k + 1) % size] * p; out[0][i] += at(0) * gain; out[1][i] += at(half) * gain; this.t += step; if (this.t >= size) this.t -= size; }
  }
}

export class Air {
  private readonly place: Place; private readonly rate: number; private readonly rnd: Dice; private readonly beds: { run(out: Float32Array[], n: number): void }[]; private readonly room: Room;
  private readonly next: number[]; private voices: Voice[] = []; private now = 0;
  constructor(place: Place, rate: number, seed = 5) {
    this.place = place; this.rate = rate; const rnd = this.rnd = dice(seed);
    this.beds = [...place.beds.map(b => new Wind(b, rate, rnd)), ...(place.loops ?? []).map(([id, g]) => new Circle(sample(id, 0), db(g), RATE / rate))];
    if (place.hum) this.beds.push(this.hum(place.hum));
    const [s, size, dark] = place.room;
    this.room = new Room(rate, s * 1.5, size * 1.15, dark);
    this.next = place.shots.map(([, from, to]) => rate * (0.4 + rnd() * from + rnd() * (to - from) * 0.6));
  }
  private hum(tones: [number, number][]) {
    const { rate, rnd } = this, t = tones.map(([f, g]) => ({ w: TAU * f / rate, g: db(g) * 1.4, p: rnd() * TAU, slow: new Drift(4, rnd), k: 1 }));
    return { run: (out: Float32Array[], n: number) => { for (const x of t) { const k = 0.6 + 0.8 * x.slow.step(n / rate), d = (k - x.k) / n; for (let i = 0; i < n; i++) { x.k += d; x.p += x.w; const v = Math.sin(x.p) * x.g * x.k; out[0][i] += v; out[1][i] += v; } x.p %= TAU; } } };
  }
  /** The next `n` samples, left and right. */
  run(n: number) {
    const { rate, rnd, now, place, next } = this, out = [new Float32Array(n), new Float32Array(n)], far = [new Float32Array(n), new Float32Array(n)];
    for (const b of this.beds) b.run(out, n);
    this.voices = this.voices.filter(v => v.run(far[0], far[1], 0, n));
    place.shots.forEach(([id, from, to, gain], i) => {
      while (next[i] < now + n) {
        const at = Math.max(0, Math.round(next[i] - now)), pan = (rnd() * 2 - 1) * 0.9, v = new Played(sample(id, Math.floor(rnd() * takes(id))), db(gain - rnd() * 6), pan, RATE / rate * (0.92 + rnd() * 0.16));
        if (v.run(far[0], far[1], at, n - at)) this.voices.push(v);
        next[i] += rate * (from + (to - from) * rnd() ** 1.4);
      }
    });
    for (let k = 0; k < 2; k++) for (let i = 0; i < n; i++) out[k][i] += far[k][i] * 0.55;
    this.room.run(far[0], far[1], out[0], out[1], n);
    this.now += n;
    return out;
  }
}
