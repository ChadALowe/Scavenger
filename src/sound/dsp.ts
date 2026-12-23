// What every sound is built from: chance, notes, filters, loudness and rooms. None of it needs a browser.

export const TAU = 2 * Math.PI;
export type Dice = () => number;
/** Random numbers from 0 to 1 that are the same every time, so that a sound is, too. */
export function dice(seed: number): Dice {
  let a = seed >>> 0;
  return () => {
    a = (a + 0x6d2b79f5) | 0;
    let t = Math.imul(a ^ (a >>> 15), 1 | a);
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t;
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
  };
}
/** Decibels as a factor. */
export const db = (x: number) => 10 ** (x / 20);

const STEPS: Record<string, number> = { C: 0, D: 2, E: 4, F: 5, G: 7, A: 9, B: 11 };
/** The number of a note such as "F#4". Middle C is 60. */
export function pitch(name: string) {
  const [, letter, sign, octave] = /^([A-G])([#b]?)(\d)$/.exec(name) ?? [];
  if (!letter) throw Error(`Not a note: ${name}`);
  return 12 * (Number(octave) + 1) + STEPS[letter] + (sign === '#' ? 1 : sign === 'b' ? -1 : 0);
}
export const hz = (note: number) => 440 * 2 ** ((note - 69) / 12);

/** A filter that can be swept while it runs. `low`, `band` and `high` hold what comes out of it. */
export class Filter {
  low = 0; band = 0; high = 0;
  private a = 0; private b = 0; private g = 0; private k = 1; private n = 1;
  set(at: number, q: number, rate: number) {
    this.g = Math.tan(Math.PI * Math.min(at / rate, 0.46));
    this.k = 1 / q;
    this.n = 1 / (1 + this.g * (this.g + this.k));
    return this;
  }
  run(x: number) {
    const band = (this.a + this.g * (x - this.b)) * this.n, low = this.b + this.g * band;
    this.a = 2 * band - this.a; this.b = 2 * low - this.b;
    this.low = low; this.band = band * this.k; this.high = x - this.band - low;
    return low;
  }
}

/** Loudness of the loudest stretch of `ms`, in LUFS. It hears like an ear does: deep sounds count for less. */
export function loudest(d: Float32Array, rate: number, ms = 100) {
  const biquad = (b0: number, b1: number, b2: number, a1: number, a2: number) => { let x1 = 0, x2 = 0, y1 = 0, y2 = 0; return (x: number) => { const y = b0 * x + b1 * x1 + b2 * x2 - a1 * y1 - a2 * y2; x2 = x1; x1 = x; y2 = y1; y1 = y; return y; }; };
  const k = Math.tan(Math.PI * 1681.97445 / rate), q = 0.70717524, vh = 1.58486470, vb = 1.25872093, a = 1 + k / q + k * k;
  const shelf = biquad((vh + vb * k / q + k * k) / a, 2 * (k * k - vh) / a, (vh - vb * k / q + k * k) / a, 2 * (k * k - 1) / a, (1 - k / q + k * k) / a);
  const h = Math.tan(Math.PI * 38.1354709 / rate), p = 0.50032704, c = 1 + h / p + h * h;
  const high = biquad(1, -2, 1, 2 * (h * h - 1) / c, (1 - h / p + h * h) / c);
  const n = Math.max(1, Math.min(d.length, Math.round(ms * rate / 1000))), past = new Float32Array(n);
  let sum = 0, top = 0;
  for (let i = 0; i < d.length; i++) {
    const y = high(shelf(d[i])), e = y * y;
    sum += e - past[i % n]; past[i % n] = e;
    if (sum > top) top = sum;
  }
  return -0.691 + 10 * Math.log10(top / n + 1e-12);
}

const LINES = [31.71, 37.11, 41.37, 47.93, 53.41, 59.87, 67.13, 73.79]; // ms
const SMEAR = [[4.77, 12.61], [3.59, 9.31]]; // ms
/** A room: eight echoes that keep feeding each other, every time a little duller. */
export class Room {
  private readonly line: Float32Array[]; private readonly len: number[]; private readonly keep: number[];
  private readonly smear: { d: Float32Array; len: number }[][];
  private readonly y = new Float64Array(8); private readonly damp = new Float64Array(8); private readonly sway = new Float64Array(4);
  private readonly mask: number; private readonly dull: number; private readonly thin: number; private readonly rate: number;
  private w = 0; private hl = 0; private hr = 0;
  /** `seconds` until it is silent, how large it is (1 is a hall), and above which pitch it swallows sound. */
  constructor(rate: number, seconds: number, size: number, dark: number) {
    this.rate = rate;
    this.len = LINES.map(ms => Math.round(ms * size * rate / 1000));
    let n = 1; while (n < this.len[7] + 64) n *= 2;
    this.mask = n - 1;
    this.line = LINES.map(() => new Float32Array(n));
    this.keep = this.len.map(l => 10 ** (-3 * l / rate / seconds) / Math.sqrt(8));
    this.smear = SMEAR.map(side => side.map(ms => ({ d: new Float32Array(Math.round(ms * rate / 1000)), len: Math.round(ms * rate / 1000) })));
    this.dull = 1 - Math.exp(-TAU * dark / rate); this.thin = 1 - Math.exp(-TAU * 170 / rate);
  }
  /** Adds what comes back of `l` and `r` to `outL` and `outR`. */
  run(l: Float32Array, r: Float32Array, outL: Float32Array, outR: Float32Array, n: number) {
    const { line, len, keep, y, damp, sway, mask, dull, thin, smear } = this;
    let { w, hl, hr } = this;
    for (let s = 0; s < n; s++, w++) {
      if (!(s & 31)) for (let i = 0; i < 4; i++) sway[i] = 6 + 5 * Math.sin(w / this.rate * (1.1 + i * 0.37) + i * 1.7); // or it would ring like a pipe
      // Nothing deep goes in: that only makes mud.
      hl += thin * (l[s] - hl); hr += thin * (r[s] - hr);
      let a = l[s] - hl + 1e-18, b = r[s] - hr + 1e-18;
      for (let k = 0; k < 2; k++) {
        const p = smear[0][k], q = smear[1][k], i = w % p.len, j = w % q.len;
        const pa = p.d[i], qb = q.d[j], va = a - 0.62 * pa, vb = b - 0.62 * qb;
        p.d[i] = va; q.d[j] = vb;
        a = pa + 0.62 * va; b = qb + 0.62 * vb;
      }
      for (let i = 0; i < 8; i++) {
        let d: number;
        if (i < 4) { const back = sway[i], whole = back | 0, part = back - whole, at = w - len[i] - whole; d = line[i][at & mask] * (1 - part) + line[i][(at - 1) & mask] * part; }
        else d = line[i][(w - len[i]) & mask];
        damp[i] += dull * (d - damp[i]);
        y[i] = damp[i] * keep[i];
      }
      outL[s] += damp[0] - damp[2] + damp[4] - damp[6]; outR[s] += damp[1] - damp[3] + damp[5] - damp[7];
      for (let h = 1; h < 8; h *= 2) for (let i = 0; i < 8; i += 2 * h) for (let j = i; j < i + h; j++) { const p = y[j], q = y[j + h]; y[j] = p + q; y[j + h] = p - q; }
      for (let i = 0; i < 8; i++) line[i][w & mask] = y[i] + (i & 1 ? b : a) * (i & 2 ? -0.35 : 0.35);
    }
    this.w = w; this.hl = hl; this.hr = hr;
  }
}
