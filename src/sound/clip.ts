// A short sound that is put together from layers: tones, noise, things that ring, and throats.
import { Filter, TAU, db, dice, loudest, type Dice } from './dsp';

export const RATE = 44100;
/** Overtones of things that are struck, as multiples of the lowest. */
export const PIPE = [1, 2.756, 5.404, 8.933, 13.34], PLATE = [1, 1.59, 2.24, 2.92, 3.46, 4.12, 4.93, 5.61, 6.72, 8.1], WOOD = [1, 2.57, 4.9, 7.1], GLASS = [1, 2.32, 4.25, 6.63, 9.38], SKIN = [1, 1.593, 2.135, 2.653, 3.155], BELL = [1, 2, 2.4, 3, 4.5, 5.33, 6.7];
/** Resonances of a mouth. */
export const A = [800, 1250, 2650], E = [480, 1850, 2550], I = [320, 2250, 3000], O = [480, 880, 2500], U = [340, 780, 2300];

/** All times are in ms, and `ms` is always how long it takes to die away. */
interface Layer { at?: number; ms: number; gain?: number; attack?: number; /** Stays at full strength for so long before it dies away. */ hold?: number }
interface Sweep extends Layer { from: number; to?: number; /** ms the sweep takes. */ glide?: number }
interface ToneOf extends Sweep { shape?: 'sine' | 'saw' | 'square'; /** A second tone bends the first: how much, and its pitch as a multiple. */ fm?: number; ratio?: number; /** Trembles: swings per second, and how deep in semitones. */ shiver?: [number, number] }
interface Hiss extends Sweep { kind?: 'low' | 'band' | 'high'; q?: number; /** 0 is smooth, 1 is torn to shreds, this many times per second. */ rough?: number; grain?: number }
interface Ring extends Layer { base: number; set?: number[]; /** How much sooner the higher ones die away. */ damp?: number; /** How much weaker the higher ones are. */ tilt?: number; spread?: number }
interface Throat extends Sweep { mouth: number[]; then?: number[]; breath?: number; rough?: number; grain?: number }

export class Clip {
  d: Float32Array;
  readonly rnd: Dice;
  constructor(ms: number, seed: number) { this.d = new Float32Array(Math.ceil(ms * RATE / 1000)); this.rnd = dice(seed); }
  /** About x. */
  near(x: number, by = 0.12) { return x * (1 + (this.rnd() * 2 - 1) * by); }
  /** When a layer starts, swells, stays and dies away, in samples. */
  private when({ at = 0, ms, attack = 1, hold = 0, glide = ms * 0.6 }: Layer & { glide?: number }) {
    const s = RATE / 1000, start = Math.round(at * s), up = Math.max(1, attack * s), stay = up + hold * s;
    return { start, up, stay, fall: Math.exp(-6.9 / (ms * s)), n: Math.min(this.d.length - start, Math.round(stay + ms * s * 1.25)), glide: Math.max(1, glide * s) };
  }

  tone(o: ToneOf) {
    const { from, to = from, gain = 1, shape = 'sine', fm = 0, ratio = 1.41, shiver: [speed, deep] = [0, 0] } = o, { d } = this, { start, up, stay, fall, n, glide } = this.when(o);
    const bend = Math.exp(Math.log(to / from) / glide), sine = shape === 'sine', square = shape === 'square';
    let p = sine ? 0 : this.rnd(), m = 0, e = 1, f = from / RATE, s = f;
    /** Rounds off the corners of a saw, which would hiss otherwise. */
    const corner = (x: number) => (x < s ? (x / s) * (2 - x / s) - 1 : x > 1 - s ? ((x - 1) / s) * ((x - 1) / s + 2) + 1 : 0);
    for (let i = 0; i < n; i++) {
      if (i >= stay) e *= fall;
      if (i < glide) f *= bend;
      s = speed ? f * (1 + deep * 0.0578 * Math.sin(TAU * speed * i / RATE)) : f;
      const g = i < up ? i / up : e;
      let v: number;
      if (sine) v = Math.sin(TAU * p + (fm ? fm * g * Math.sin(TAU * m) : 0));
      else { v = (2 * p - 1 - corner(p)) * 0.6; if (square) { const q = p < 0.5 ? p + 0.5 : p - 0.5; v = (v - (2 * q - 1 - corner(q)) * 0.6) * 0.7; } }
      d[start + i] += v * g * gain;
      p += s; if (p >= 1) p -= 1;
      if (fm) m = (m + s * ratio) % 1;
    }
    return this;
  }
  hiss(o: Hiss) {
    const { from, to = from, gain = 1, kind = 'band', q = 0.8, rough = 0, grain = 40 } = o, { d, rnd } = this, { start, up, stay, fall, n, glide } = this.when(o);
    const f = new Filter(), way = Math.log(to / from), step = Math.max(1, Math.round(RATE / grain));
    let fit = 1, was = 1, next = 1, e = 1;
    for (let i = 0; i < n; i++) {
      if (!(i & 31)) { // narrow bands of noise are weak: even that out
        const at = from * Math.exp(way * Math.min(1, i / glide)), width = kind === 'band' ? 1.57 * at / q : kind === 'low' ? 1.11 * at : RATE / 2 - Math.min(at, RATE * 0.4);
        f.set(at, kind === 'band' ? q : 0.7, RATE); fit = 0.62 * gain * Math.sqrt(RATE / 2 / Math.min(width, RATE / 2));
      }
      if (i >= stay) e *= fall;
      if (rough && !(i % step)) { was = next; next = 1 - rough * rnd() ** 0.6; }
      f.run(rnd() * 2 - 1);
      d[start + i] += (kind === 'band' ? f.band : kind === 'low' ? f.low : f.high) * fit * (i < up ? i / up : e) * (rough ? was + (next - was) * (i % step) / step : 1);
    }
    return this;
  }
  ring({ at = 0, ms, gain = 1, attack = 0, base, set = PIPE, damp = 0.5, tilt = 0.5, spread = 0.012 }: Ring) {
    const { d, rnd } = this, start = Math.round(at * RATE / 1000), up = attack * RATE / 1000;
    set.forEach((ratio, k) => {
      const f = base * ratio * (1 + (rnd() * 2 - 1) * spread), n = ms / (1 + damp * k) * RATE / 1000;
      if (f > RATE * 0.42 || n < 8) return;
      const r = Math.exp(-6.9 / n), w = TAU * f / RATE, c = 2 * r * Math.cos(w), r2 = r * r, end = Math.min(d.length, start + Math.round(n * 1.3));
      let a = 0, b = gain * (0.6 + 0.4 * rnd()) / (k + 1) ** tilt * r * Math.sin(w) * (k % 2 ? -1 : 1);
      for (let i = start; i < end; i++) { d[i] += up && i - start < up ? a * (i - start) / up : a; const y = c * b - r2 * a; a = b; b = y; }
    });
    return this;
  }
  throat(o: Throat) {
    const { from, to = from, gain = 1, mouth, then = mouth, breath = 0.25, rough = 0, grain = 28 } = o, { d, rnd } = this, { start, up, stay, fall, n, glide } = this.when({ attack: 14, ...o });
    const way = Math.log(to / from), [f1, f2, f3] = mouth.map(() => new Filter());
    let p = 0, wander = 0, soft = 0, g = 0, shake = 1, e = 1, pace = 0;
    for (let i = 0; i < n; i++) {
      if (!(i & 31)) {
        const k = Math.min(1, i / glide), at = (j: number) => mouth[j] * (then[j] / mouth[j]) ** k;
        f1.set(at(0), 5, RATE); f2.set(at(1), 7, RATE); f3.set(at(2), 9, RATE);
        wander += 0.02 * (rnd() * 2 - 1) - wander * 0.03;
        pace = from * Math.exp(way * k) * (1 + wander) / RATE;
      }
      if (i >= stay) e *= fall;
      p += pace;
      if (p >= 1) { p -= 1; shake = 1 - rough * 0.35 * rnd(); }
      soft += 0.2 * ((2 * p - 1) * shake - soft); // a voice is softer than a saw
      const x = soft + (rnd() * 2 - 1) * breath;
      f1.run(x); f2.run(x); f3.run(x);
      if (rough) { g += grain / RATE; if (g >= 1) g -= 1; }
      d[start + i] += (f1.band + f2.band * 0.62 + f3.band * 0.3) * 1.7 * gain * (i < up ? i / up : e) * (rough ? 1 - rough * (0.5 + 0.5 * Math.cos(TAU * g)) : 1);
    }
    return this;
  }
  /** Do something `n` times within `ms`, mostly at first. */
  many(n: number, ms: number, f: (at: number, i: number) => void, from = 0, crowd = 1.8) { for (let i = 0; i < n; i++) f(from + ms * this.rnd() ** crowd, i); return this; }

  /** Overdrive: presses everything together, which makes it thick and loud. */
  drive(k: number) {
    const { d } = this, top = d.reduce((t, x) => Math.max(t, Math.abs(x)), 1e-6);
    for (let i = 0; i < d.length; i++) d[i] = Math.tanh(d[i] / top * k);
    return this;
  }
  through(kind: 'low' | 'band' | 'high', at: number, q = 0.7) { const f = new Filter().set(at, q, RATE), { d } = this; for (let i = 0; i < d.length; i++) { f.run(d[i]); d[i] = f[kind]; } return this; }
  echo(ms: number, gain: number) { const { d } = this, n = Math.round(ms * RATE / 1000); for (let i = n; i < d.length; i++) d[i] += d[i - n] * gain; return this; }

  /** Ready to be played, this loud. `loop`: ms at the end that melt into the start, for a sound that goes on and on. */
  done(level: number, loop = 0) {
    const f = new Filter().set(32, 0.7, RATE);
    let d = this.d.map(x => { f.run(x); return f.high; });
    if (loop) {
      const n = Math.round(loop * RATE / 1000), long = d.length - n, out = d.slice(0, long);
      for (let i = 0; i < n; i++) { const k = i / n; out[i] = d[i] * Math.sqrt(k) + d[long + i] * Math.sqrt(1 - k); }
      d = out;
    } else { // cut off what nobody hears any more
      const low = d.reduce((t, x) => Math.max(t, Math.abs(x)), 0) * 0.0022;
      let end = d.length;
      while (end > 800 && Math.abs(d[end - 1]) < low) end--;
      d = d.slice(0, Math.min(d.length, end + 300));
      for (let k = 0; k < 400; k++) d[d.length - 1 - k] *= k / 400;
    }
    const g = db(level - loudest(d, RATE));
    for (let i = 0; i < d.length; i++) { const x = d[i] * g, a = Math.abs(x); d[i] = a < 0.7 ? x : Math.sign(x) * (0.7 + 0.28 * Math.tanh((a - 0.7) / 0.28)); } // never clips
    return d;
  }
}
