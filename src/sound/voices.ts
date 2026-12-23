// The instruments of the music. Each note is a voice that adds its own samples until it has died away.
import { Filter, TAU, hz, type Dice } from './dsp';

export interface Voice {
  /** Adds the next `n` samples, from place `at` on. False once it is over. */
  run(l: Float32Array, r: Float32Array, at: number, n: number): boolean;
}
/** A note to play. `seconds` is how long it is held. `pan`: -1 is left, 1 is right. */
export interface Note { note: number; power: number; seconds: number; pan: number; rate: number; rnd: Dice; /** The note before, to slide from. */ from?: number }
export type Instrument = (n: Note) => Voice[];

/** A note is over once it has been silent for so many samples. */
const GONE = 3000;
const left = (pan: number) => Math.cos((pan + 1) * Math.PI / 4), right = (pan: number) => Math.sin((pan + 1) * Math.PI / 4);

// --- strings that are plucked ----------------------------------------------------
interface Plucked {
  /** Seconds a low note rings. */ ring: number;
  /** Decibels that tones around 2 kHz lose per second. */ dull: number;
  /** How bright a hard stroke is, 0 to 1. */ bright: number;
  /** Where it is plucked, as a part of the string. */ pick: number;
  gain: number; /** Seconds until it is silent after it is let go. */ stop?: number;
}
/** A string: one swing that runs round in a loop, and gets a little duller each time. */
class Pluck implements Voice {
  private readonly line: Float32Array; private readonly l: number; private readonly r: number; private readonly soft: number; private readonly keep: number; private readonly tune: number; private readonly fall: number;
  private p = 0; private y0 = 0; private x1 = 0; private y1 = 0; private left: number; private level = 1; private still = 0;
  constructor(f: number, { power, seconds, pan, rate, rnd }: Note, { ring, dull, bright, pick, gain, stop = 0.12 }: Plucked) {
    const q = 10 ** (-dull / f / 10), c = 1 - q * Math.cos(TAU * 2000 / rate), s = this.soft = Math.max(0.02, (c - Math.sqrt(c * c - (1 - q) ** 2)) / (1 - q));
    const w = TAU * f / rate, lag = Math.atan2(s * Math.sin(w), 1 - s * Math.cos(w)) / w; // the filter in the loop takes time, too
    const n = Math.max(4, Math.floor(rate / f - lag - 0.3)), rest = rate / f - lag - n;
    this.tune = (1 - rest) / (1 + rest);
    this.keep = 0.001 ** (1 / (f * ring * (180 / Math.max(90, f)) ** 0.45));
    this.fall = 0.001 ** (1 / (stop * rate)); this.left = seconds * rate;
    // The finger pulls the string into a corner and lets go. Hard strokes are brighter, and some of it is just the skin.
    const line = this.line = new Float32Array(n), hole = Math.max(1, Math.round(n * pick)), skin = Float32Array.from({ length: n }, () => rnd() - 0.5), k = 1 - Math.exp(-TAU * (300 + 1.6 * f + 5200 * power * power * bright) / rate);
    let y = 0, mean = 0, sum = 0;
    for (let i = 0; i < 2 * n; i++) { const j = i % n; y += k * ((j < hole ? 1 : -hole / (n - hole)) + (skin[j] - skin[(j + n - hole) % n]) * 0.5 - y); if (i >= n) { line[j] = y; mean += y / n; } }
    for (let i = 0; i < n; i++) { line[i] -= mean; sum += line[i] * line[i] / n; }
    const g = gain * (0.25 + 0.75 * power) * 0.16 / Math.sqrt(sum + 1e-9);
    this.l = g * left(pan); this.r = g * right(pan);
  }
  run(l: Float32Array, r: Float32Array, at: number, n: number) {
    const { line, soft, keep, tune, fall } = this, size = line.length;
    let { p, y0, x1, y1, level } = this, top = 0;
    for (let i = at; i < at + n; i++) {
      const x = line[p];
      y0 = x + soft * (y0 - x);
      const y = keep * y0, z = tune * (y - y1) + x1;
      x1 = y; y1 = z; line[p] = z;
      if (++p === size) p = 0;
      if (--this.left < 0) level *= fall;
      const v = x * level;
      l[i] += v * this.l; r[i] += v * this.r;
      if (v > top) top = v; else if (-v > top) top = -v;
    }
    this.p = p; this.y0 = y0; this.x1 = x1; this.y1 = y1; this.level = level;
    this.still = top * (this.l + this.r) > 2e-5 ? 0 : this.still + n;
    return this.still < GONE;
  }
}
/** Two strings, hardly out of tune with each other, make it sound like wood and not like a machine. */
const plucked = (how: Plucked, twin = 0): Instrument => n => {
  const f = hz(n.note);
  return twin ? [new Pluck(f * 2 ** (-twin / 2400), { ...n, pan: n.pan - 0.12 }, { ...how, gain: how.gain * 0.66 }), new Pluck(f * 2 ** (twin / 2400), { ...n, pan: n.pan + 0.12 }, { ...how, gain: how.gain * 0.5, dull: how.dull * 1.3, ring: how.ring * 1.3 })] : [new Pluck(f, n, how)];
};

// --- things that are struck --------------------------------------------------------
/** A tone of a struck thing: its pitch, how strong it is and how many seconds it rings. */
type Mode = [f: number, gain: number, seconds: number];
class Struck implements Voice {
  private readonly m: Float64Array; private readonly buf = new Float32Array(1024); private readonly l: number; private readonly r: number; private readonly soft: number; private readonly fall: number;
  private t = 0; private left: number; private level = 1; private still = 0;
  constructor(modes: Mode[], soft: number, { seconds, pan, rate }: Note, stop: number) {
    const good = modes.filter(([f]) => f < rate * 0.42);
    this.m = new Float64Array(good.length * 4);
    good.forEach(([f, g, s], i) => { const k = 0.001 ** (1 / (s * rate)), w = TAU * f / rate; this.m.set([0, g * k * Math.sin(w), 2 * k * Math.cos(w), k * k], i * 4); });
    this.l = left(pan); this.r = right(pan); this.soft = Math.max(1, soft * rate);
    this.fall = 0.001 ** (1 / (stop * rate)); this.left = seconds * rate;
  }
  run(l: Float32Array, r: Float32Array, at: number, n: number) {
    const { m, buf } = this;
    let top = 0;
    for (let done = 0; done < n;) {
      const k = Math.min(1024, n - done);
      buf.fill(0, 0, k);
      for (let i = 0; i < m.length; i += 4) {
        let a = m[i], b = m[i + 1];
        const c = m[i + 2], d = m[i + 3];
        if (Math.abs(a) + Math.abs(b) < 1e-7) continue;
        for (let j = 0; j < k; j++) { buf[j] += a; const next = c * b - d * a; a = b; b = next; }
        m[i] = a; m[i + 1] = b;
      }
      for (let j = 0; j < k; j++, this.t++) {
        if (--this.left < 0) this.level *= this.fall;
        const v = buf[j] * this.level * (this.t < this.soft ? 0.5 - 0.5 * Math.cos(Math.PI * this.t / this.soft) : 1);
        l[at + done + j] += v * this.l; r[at + done + j] += v * this.r;
        if (v > top) top = v; else if (-v > top) top = -v;
      }
      done += k;
    }
    this.still = top > 2e-5 ? 0 : this.still + n;
    return this.still < GONE;
  }
}
/** A piano with felt between its hammers and strings. */
const felt = (gain: number, soft = 0.006): Instrument => n => {
  const f = hz(n.note), modes: Mode[] = [], g = gain * (0.3 + 0.7 * n.power) * 0.2, long = Math.min(9, 7 * (220 / f) ** 0.55);
  for (let k = 1; k < 13; k++) {
    const p = k * f * Math.sqrt(1 + 0.00055 * k * k), a = g * Math.abs(Math.sin(Math.PI * k * 0.121)) * 2.4 * Math.exp(-(k - 1) * (0.62 - 0.3 * n.power)) / k ** 0.35, s = long / (1 + 0.32 * (k - 1));
    modes.push([p * (1 - 0.00012), a * 0.7, s * 0.4]);
    if (k < 5) modes.push([p * (1 + 0.00021), a * 0.36, s]); // what is left once the first strength is gone
  }
  modes.push([92, g * 0.34, 0.09], [171, g * 0.24, 0.07], [263, g * 0.12, 0.05]); // the wood
  return [new Struck(modes, soft, n, 0.35)];
};
/** Small struck things. `set`: tones as multiples of the note, with their strength and how long they ring next to the first. */
const struck = (set: Mode[], seconds: number, gain: number, soft = 0.001): Instrument => n => {
  const f = hz(n.note), long = seconds * (440 / f) ** 0.5, g = gain * (0.25 + 0.75 * n.power) * 0.22;
  return [new Struck(set.map(([k, a, s]): Mode => [f * k * (1 + (n.rnd() - 0.5) * 0.0012), g * a * (k > 1.5 ? 0.35 + 0.65 * n.power : 1), long * s]), soft, n, 0.5)];
};

// --- tones that are held -----------------------------------------------------------
const SIZE = 2048;
const tables = new Map<string, Float32Array>();
/** One swing of a tone, made of its overtones. `shape` says how strong the one at a pitch is. */
function table(name: string, f: number, shape: (f: number, k: number) => number, rate: number) {
  const key = `${name}${f.toFixed(1)}`, known = tables.get(key);
  if (known) return known;
  const out = new Float32Array(SIZE + 1), most = Math.min(48, Math.floor(Math.min(11000, rate * 0.42) / f));
  let sum = 0;
  for (let k = 1; k <= most; k++) {
    const a = shape(k * f, k), turn = k * k * 0.7; // spread out, or they would all peak at once
    if (a < 1e-4) continue;
    sum += a * a / 2;
    for (let i = 0; i < SIZE; i++) out[i] += a * Math.sin(TAU * k * i / SIZE + turn);
  }
  const g = 0.2 / Math.sqrt(sum + 1e-9);
  for (let i = 0; i < SIZE; i++) out[i] *= g;
  out[SIZE] = out[0];
  if (tables.size > 160) tables.clear();
  tables.set(key, out);
  return out;
}
interface Held {
  name: string; shape: (f: number, k: number) => number;
  /** A brighter tone it grows into while it swells. */ bright?: (f: number, k: number) => number;
  gain: number;
  /** Seconds to swell and to fade. */ rise: number; fade: number;
  /** Players: how far out of tune, in cents, and how far apart they sit. */ tune: number[]; wide: number;
  /** Swings per second, cents, and seconds until it sets in. */ vibrato?: [number, number, number];
  /** How much breath or bow is heard. */ breath?: number;
  /** It fades by itself within these seconds, like a plucked one. */ short?: number;
  slide?: number;
}
class Tone implements Voice {
  private readonly a: Float32Array; private readonly b: Float32Array | null; private readonly h: Held; private readonly n: Note; private readonly f: number;
  private readonly p: number[]; private readonly inc: number[]; private readonly gl: number[]; private readonly gr: number[]; private readonly swing: number[];
  private readonly air = new Filter(); private t = 0; private env = 0; private readonly end: number; private readonly g: number;
  constructor(n: Note, h: Held) {
    const { rate, rnd } = n, f = this.f = hz(n.note);
    this.h = h; this.n = n;
    this.a = table(h.name, f, h.shape, rate); this.b = h.bright ? table(`${h.name}+`, f, h.bright, rate) : null;
    this.p = h.tune.map(() => rnd() * SIZE); this.inc = h.tune.map(() => 0); this.swing = h.tune.map(() => rnd() * TAU);
    const many = h.tune.length, seat = (i: number) => Math.max(-1, Math.min(1, n.pan + (many > 1 ? h.wide * (2 * i / (many - 1) - 1) : 0)));
    this.gl = h.tune.map((_, i) => left(seat(i)) / Math.sqrt(many)); this.gr = h.tune.map((_, i) => right(seat(i)) / Math.sqrt(many));
    this.end = Math.max(n.seconds, h.rise * 0.7) * rate; this.g = h.gain * (0.3 + 0.7 * n.power);
    this.air.set(Math.min(f * 2.2, 6000), 2.5, rate);
  }
  run(l: Float32Array, r: Float32Array, at: number, n: number) {
    const { a, b, h, p, inc, gl, gr, swing, air, f, end, g } = this, { rate, rnd, from, power } = this.n, up = 1 / (h.rise * rate), down = 1 / (h.fade * rate), many = p.length;
    for (let i = 0; i < n; i++, this.t++) {
      const { t } = this;
      if (!(t & 31)) {
        const s = t / rate, [speed, cents, wait] = h.vibrato ?? [0, 0, 0], deep = cents * Math.min(1, Math.max(0, s - wait) * 2.5), slip = from !== undefined && h.slide ? (from - this.n.note) * 100 * Math.exp(-s / h.slide * 3) : 0;
        for (let k = 0; k < many; k++) inc[k] = f * 2 ** ((h.tune[k] + slip + deep * Math.sin(TAU * speed * (1 + k * 0.07) * s + swing[k])) / 1200) * SIZE / rate;
      }
      if (t < end) this.env = Math.min(1, this.env + up); else if ((this.env -= down) <= 0) return false;
      const e = this.env * this.env * (3 - 2 * this.env), v = e * g * (h.short ? Math.exp(-t / rate / h.short * 3) : 1), mix = b ? e * (0.25 + 0.75 * power) * (h.short ? Math.exp(-t / rate / h.short * 5) : 1) : 0;
      let x = 0, y = 0;
      for (let k = 0; k < many; k++) {
        const q = p[k], j = q | 0, part = q - j;
        let s = a[j] + (a[j + 1] - a[j]) * part;
        if (b) s += (b[j] + (b[j + 1] - b[j]) * part - s) * mix;
        x += s * gl[k]; y += s * gr[k];
        const next = q + inc[k]; p[k] = next >= SIZE ? next - SIZE : next;
      }
      if (h.breath) { air.run(rnd() * 2 - 1); const w = air.band * h.breath; x += w; y += w; }
      l[at + i] += x * v; r[at + i] += y * v;
    }
    return true;
  }
}
const held = (h: Held): Instrument => n => [new Tone(n, h)];
/** Resonances of a body or a mouth: [pitch, width, strength]. */
const body = (tilt: number, peaks: [number, number, number][], floor = 0.12) => (f: number, k: number) => (floor + peaks.reduce((s, [at, wide, much]) => s + much * Math.exp(-(((f - at) / wide) ** 2)), 0)) / k ** tilt * Math.exp(-f / 5200);

// --- drums -----------------------------------------------------------------------
/** Plays a sound that was made before. */
export class Played implements Voice {
  private readonly d: Float32Array; private readonly speed: number; private readonly l: number; private readonly r: number;
  private t = 0;
  constructor(d: Float32Array, gain: number, pan: number, speed: number) { this.d = d; this.speed = speed; this.l = gain * left(pan); this.r = gain * right(pan); }
  run(l: Float32Array, r: Float32Array, at: number, n: number) {
    const { d, speed } = this, last = d.length - 1;
    let { t } = this;
    for (let i = at; i < at + n && t < last; i++, t += speed) { const j = t | 0, v = d[j] + (d[j + 1] - d[j]) * (t - j); l[i] += v * this.l; r[i] += v * this.r; }
    this.t = t;
    return t < last;
  }
}

// --- the band --------------------------------------------------------------------
export const INSTRUMENTS = {
  guitar: plucked({ ring: 5.5, dull: 42, bright: 0.45, pick: 0.17, gain: 1 }, 2.4),
  /** Plucked near the bridge, for tunes. */
  lead: plucked({ ring: 6, dull: 34, bright: 0.6, pick: 0.13, gain: 1.05 }, 1.8),
  /** The palm rests on the strings. */
  muted: plucked({ ring: 0.55, dull: 150, bright: 0.5, pick: 0.09, gain: 1.15, stop: 0.05 }),
  /** Short and light, for patterns that run on and on. */
  runner: plucked({ ring: 0.95, dull: 60, bright: 0.55, pick: 0.14, gain: 0.9, stop: 0.1 }),
  upright: plucked({ ring: 3.2, dull: 110, bright: 0.2, pick: 0.31, gain: 1.5, stop: 0.16 }),
  piano: felt(1),
  /** A comb of steel teeth, plucked by a drum with pins. */
  box: struck([[1, 1, 1], [2.003, 0.2, 0.5], [6.27, 0.3, 0.16], [9.1, 0.05, 0.08], [17.5, 0.05, 0.05]], 2.1, 0.9),
  kalimba: struck([[1, 1, 1], [2.01, 0.16, 0.55], [5.42, 0.22, 0.13], [8.9, 0.07, 0.07]], 1.35, 1),
  marimba: struck([[1, 1, 1], [3.93, 0.34, 0.3], [9.2, 0.12, 0.1]], 0.85, 1.1, 0.002),
  bell: struck([[1, 0.8, 1], [2.32, 0.4, 0.62], [4.25, 0.25, 0.4], [6.63, 0.12, 0.22]], 3.4, 0.7),
  /** Warm and slow, far in the back. */
  pad: held({ name: 'pad', shape: (f, k) => Math.exp(-f / 900) / k ** 0.9, gain: 1, rise: 1.6, fade: 2.6, tune: [-7, 5, -3, 8], wide: 0.75 }),
  /** The deep hum under a scene. Its overtones keep it alive on small speakers. */
  drone: held({ name: 'drone', shape: (f, k) => (0.25 + Math.exp(-(((f - 290) / 160) ** 2))) / k ** 0.8 * Math.exp(-f / 1300), gain: 1, rise: 2.4, fade: 3.2, tune: [-4, 4, 0.5], wide: 0.5 }),
  /** A harmonium: reeds and air. */
  reed: held({ name: 'reed', shape: body(0.55, [[420, 260, 1], [1250, 420, 0.42], [2300, 500, 0.12]]), gain: 0.95, rise: 0.38, fade: 0.55, tune: [-3, 3.5], wide: 0.35, breath: 0.012 }),
  strings: held({ name: 'strings', shape: body(0.75, [[330, 170, 0.9], [620, 220, 0.7], [1500, 600, 0.5]]), bright: body(0.55, [[330, 170, 0.8], [620, 240, 0.8], [1900, 1100, 0.7]]), gain: 0.95, rise: 0.75, fade: 1.1, tune: [-9, 6, -4, 10], wide: 0.7, vibrato: [5.1, 7, 0.3], breath: 0.01 }),
  /** Short strokes of the bow. */
  bows: held({ name: 'bows', shape: body(0.7, [[280, 150, 0.9], [560, 220, 0.8], [1700, 800, 0.4]]), bright: body(0.45, [[280, 150, 0.7], [600, 260, 0.9], [2200, 1200, 0.9]]), gain: 1.1, rise: 0.022, fade: 0.09, tune: [-7, 5, 9], wide: 0.45, breath: 0.02, short: 0.42 }),
  cello: held({ name: 'cello', shape: body(0.62, [[240, 90, 1], [430, 110, 0.8], [720, 180, 0.6], [1500, 500, 0.3]]), bright: body(0.5, [[240, 100, 0.8], [430, 130, 0.9], [760, 220, 0.8], [2100, 900, 0.5]]), gain: 1.1, rise: 0.16, fade: 0.34, tune: [-2, 2.5], wide: 0.12, vibrato: [5.3, 13, 0.28], breath: 0.016, slide: 0.09 }),
  /** Somebody bends a saw and strokes it with a bow. */
  saw: held({ name: 'saw', shape: (_f, k) => [0, 1, 0.09, 0.05, 0.012][k] ?? 0, gain: 0.85, rise: 0.2, fade: 0.5, tune: [0, 1.5], wide: 0.2, vibrato: [5.6, 24, 0.22], breath: 0.012, slide: 0.17 }),
  flute: held({ name: 'flute', shape: (_f, k) => [0, 1, 0.34, 0.2, 0.07, 0.05, 0.02][k] ?? 0, gain: 0.8, rise: 0.09, fade: 0.22, tune: [0], wide: 0, vibrato: [4.8, 9, 0.4], breath: 0.06, slide: 0.05 }),
  choir: held({ name: 'choir', shape: body(0.4, [[400, 130, 1], [800, 170, 0.5], [2600, 420, 0.14]], 0.03), gain: 1, rise: 1.1, fade: 1.7, tune: [-11, 7, -5, 12], wide: 0.8, vibrato: [5, 11, 0.2], breath: 0.03 }),
  brass: held({ name: 'brass', shape: body(0.9, [[420, 300, 1]], 0.2), bright: body(0.3, [[600, 420, 0.9], [1500, 900, 0.8]], 0.1), gain: 1.15, rise: 0.045, fade: 0.16, tune: [-6, 4, 9], wide: 0.4, breath: 0.01, slide: 0.03 }),
  round: held({ name: 'round', shape: (f, k) => Math.exp(-f / 420) / k ** 0.5, gain: 1.25, rise: 0.012, fade: 0.09, tune: [0], wide: 0, short: 1.5 }),
  /** The boss: a saw blade of a bass. */
  grit: held({ name: 'grit', shape: (f, k) => (0.35 + Math.exp(-(((f - 900) / 700) ** 2))) / k ** 0.75, gain: 1.2, rise: 0.004, fade: 0.05, tune: [-9, 8], wide: 0.25, short: 0.85 }),
} satisfies Record<string, Instrument>;
export type InstrumentId = keyof typeof INSTRUMENTS;
