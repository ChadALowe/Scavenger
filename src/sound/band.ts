// Plays a tune: hands its notes to the instruments and mixes them in a room. It makes two layers that fit together, a calm one and one for fights.
import { Filter, Room, TAU, db, dice, pitch, type Dice } from './dsp';
import { INSTRUMENTS, Played, type InstrumentId, type Voice } from './voices';
import { RATE } from './clip';
import { sample, takes, type ClipId } from './clips';

/** One player: an instrument, or "kit" for drums. */
export interface Part {
  play: InstrumentId | 'kit';
  /** Decibels. */ gain: number;
  pan?: number;
  /** How much of it the room gives back. */ send?: number;
  /** Only heard in fights. */ hot?: true;
  /** An echo: after how many beats, and how much of it comes again. */ echo?: [beats: number, again: number];
  /** The hollow body of a guitar. */ body?: true;
  /** Wavers like a worn record, by about so many cents. */ worn?: number;
  drive?: number;
  /** How far beside the beat it may be, in ms. */ loose?: number;
}
export type Play = (part: string, beat: number, note: number | string, beats: number, power?: number) => void;
export interface Tune {
  bpm: number; /** In a bar. */ beats: number;
  /** Seconds, size and dullness of the room. */ room: [number, number, number];
  /** Decibels on top, so that all tunes are equally loud. */ gain: number;
  band: Record<string, Part>;
  /** How many bars it has, and which one comes after the last. */ bars: number; from: number;
  /** Writes down bar `n`. `round`: how often it has started over. */
  write(n: number, play: Play, rnd: Dice, round: number): void;
}

interface Event { at: number; note: number | string; seconds: number; power: number }
interface Channel { part: Part; l: Float32Array; r: Float32Array; voices: Voice[]; events: Event[]; gain: number; last?: number; fx: ((l: Float32Array, r: Float32Array, n: number) => void)[] }
/** Presses down what is too loud, so that it never cracks. */
const tame = (d: Float32Array, n: number) => { for (let i = 0; i < n; i++) { const a = Math.abs(d[i]); if (a > 0.6) d[i] = Math.sign(d[i]) * (0.6 + 0.36 * Math.tanh((a - 0.6) / 0.36)); } };

export class Band {
  private readonly tune: Tune; private readonly rate: number; private readonly rnd: Dice; private readonly parts = new Map<string, Channel>(); private readonly rooms: Room[]; private readonly beat: number;
  private now = 0; private bar = 0; private barAt: number; private round = 0;
  private sends: Float32Array[] = [];
  constructor(tune: Tune, rate: number, seed = 11) {
    this.tune = tune; this.rate = rate; this.rnd = dice(seed);
    this.beat = 60 / tune.bpm * rate; this.barAt = 0.05 * rate;
    this.rooms = [0, 1].map(() => new Room(rate, ...tune.room));
    for (const [name, part] of Object.entries(tune.band)) this.parts.set(name, { part, l: new Float32Array(0), r: new Float32Array(0), voices: [], events: [], gain: db(part.gain + tune.gain), fx: this.effects(part) });
  }

  private effects({ body, worn, echo, drive }: Part) {
    const { rate } = this, fx: Channel['fx'] = [];
    if (drive) fx.push((l, r, n) => { for (let i = 0; i < n; i++) { l[i] = Math.tanh(l[i] * drive) / drive ** 0.6; r[i] = Math.tanh(r[i] * drive) / drive ** 0.6; } });
    if (body) {
      const peaks = [0, 1].map(() => ([[104, 2.6, 0.75], [208, 3.2, 0.65], [415, 2.6, 0.3]] as const).map(([at, q, g]) => ({ f: new Filter().set(at, q, rate), g })));
      fx.push((...sides) => { const n = sides[2]; peaks.forEach((p, k) => { const d = sides[k] as Float32Array; for (let i = 0; i < n; i++) { const x = d[i]; let y = x; for (const { f, g } of p) { f.run(x); y += f.band * g; } d[i] = y * 0.8; } }); });
    }
    if (worn) {
      const size = 4096, tape = [new Float32Array(size), new Float32Array(size)], slow = worn / 1731 / TAU; // a longer way means a deeper tone
      let w = 0, drift = 0;
      fx.push((l, r, n) => {
        for (let i = 0; i < n; i++, w++) {
          if (!(w & 1023)) drift += (this.rnd() - 0.5) * 0.35 - drift * 0.06;
          const t = w / rate, back = Math.min(size - 3, (0.014 + slow * (Math.sin(TAU * 0.53 * t) / 0.53 * 0.6 + drift + Math.sin(TAU * 6.3 * t) / 6.3 * 0.35)) * rate), whole = back | 0, part = back - whole;
          for (let k = 0; k < 2; k++) { const d = k ? r : l, m = tape[k]; m[w & 4095] = d[i]; d[i] = m[(w - whole) & 4095] * (1 - part) + m[(w - whole - 1) & 4095] * part; }
        }
      });
    }
    if (echo) {
      const size = Math.max(1, Math.round(echo[0] * 60 / this.tune.bpm * rate)), a = new Float32Array(size), b = new Float32Array(size), again = echo[1];
      let w = 0, la = 0, lb = 0;
      fx.push((l, r, n) => { // it wanders from one side to the other, and gets duller
        for (let i = 0; i < n; i++) { const x = a[w], y = b[w]; la += 0.28 * (x - la); lb += 0.28 * (y - lb); a[w] = l[i] * again * 1.3 + lb * again; b[w] = la * again + r[i] * again * 0.4; l[i] += x; r[i] += y; if (++w === size) w = 0; }
      });
    }
    return fx;
  }

  private write() {
    const { tune, beat, rnd, barAt } = this;
    tune.write(this.bar, (name, at, note, beats, power = 0.7) => {
      const c = this.parts.get(name);
      if (!c) throw Error(`Nobody plays "${name}"`);
      const { loose = c.part.play === 'kit' ? 5 : 9 } = c.part;
      c.events.push({ at: Math.round(barAt + at * beat + (rnd() - 0.5) * 2 * loose * this.rate / 1000), note, seconds: beats * beat / this.rate, power: Math.min(1, power * (0.93 + rnd() * 0.14)) });
    }, rnd, this.round);
    this.barAt += tune.beats * beat;
    if (++this.bar >= tune.bars) { this.bar = tune.from; this.round++; }
  }

  /** The next `n` samples: left and right of the calm layer, then of the one for fights. */
  next(n: number) {
    const out = Array.from({ length: 4 }, () => new Float32Array(n)), { rate, rnd, now } = this;
    if (this.sends.length !== 4 || this.sends[0].length < n) this.sends = Array.from({ length: 4 }, () => new Float32Array(n));
    for (const s of this.sends) s.fill(0);
    while (this.barAt < now + n + this.beat) this.write();
    for (const c of this.parts.values()) {
      const { part, events } = c;
      if (c.l.length < n) { c.l = new Float32Array(n); c.r = new Float32Array(n); }
      const { l, r } = c;
      l.fill(0); r.fill(0);
      c.voices = c.voices.filter(v => v.run(l, r, 0, n));
      const due = events.filter(e => e.at < now + n).sort((a, b) => a.at - b.at);
      if (due.length) c.events = events.filter(e => e.at >= now + n);
      for (const { at, note, seconds, power } of due) {
        const start = Math.max(0, at - now), pan = part.pan ?? 0;
        let fresh: Voice[];
        if (part.play === 'kit') { const id = note as ClipId; fresh = [new Played(sample(id, Math.floor(rnd() * takes(id))), power ** 1.4, pan, RATE / rate * (0.985 + rnd() * 0.03))]; }
        else { const at = typeof note === 'string' ? pitch(note) : note; fresh = INSTRUMENTS[part.play]({ note: at, power, seconds, pan, rate, rnd, from: c.last }); c.last = at; }
        for (const v of fresh) if (v.run(l, r, start, n - start)) c.voices.push(v);
      }
      for (const f of c.fx) f(l, r, n);
      const k = part.hot ? 2 : 0, [ol, or, sl, sr] = [out[k], out[k + 1], this.sends[k], this.sends[k + 1]], g = c.gain, s = g * (part.send ?? 0.2);
      for (let i = 0; i < n; i++) { ol[i] += l[i] * g; or[i] += r[i] * g; sl[i] += l[i] * s; sr[i] += r[i] * s; }
    }
    this.rooms.forEach((room, k) => room.run(this.sends[2 * k], this.sends[2 * k + 1], out[2 * k], out[2 * k + 1], n));
    for (const d of out) tame(d, n);
    this.now += n;
    return out;
  }
}
