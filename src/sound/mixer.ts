// The mixing desk: plays what the studio makes. This is the only place that touches the browser's own audio.
import type { PlaceId } from './air';
import type { ClipId } from './clips';
import { BLOCK, LAP, type Ask, type Tell } from './orders';
import type { TuneId } from './tunes';

/** Seconds of music that are kept ready. */
const AHEAD = 2;
/** Most effects at once. */
const CROWD = 40;
/** The guard at the end makes everything louder by about this much. That is taken away again. */
const TRIM = 0.7;
const AIR = 1.4;

interface Clip { loop: boolean; takes: AudioBuffer[]; take: number; last: number }
/** Something endless: a tune or the noise of a place. */
interface Flow {
  id: number; tune?: TuneId; place?: PlaceId; ways: GainNode[]; on: boolean;
  /** Until when it is there already, how many blocks are on their way, and when it has faded out. */
  until: number; asked: number; gone: number;
  playing: Set<AudioBufferSourceNode>;
}
/** With what each of its knobs was last turned to: not every browser tells where they are. */
interface Hum { src: AudioBufferSourceNode; gain: GainNode; pan: StereoPannerNode; seen: boolean; level: number; side: number; speed: number }
interface Walls { in: GainNode; out: GainNode; gone: number }
interface Desk { ctx: AudioContext; all: GainNode; music: GainNode; effects: GainNode; mood: BiquadFilterNode; dip: GainNode; hot: GainNode; air: GainNode; send: GainNode; /** The last one is where the hero is. */ walls: Walls[] }
export interface How { gain?: number; pan?: number; speed?: number; /** Seconds from now. */ after?: number; /** Without the echo of the place. */ dry?: boolean }

export class Mixer {
  private desk: Desk | null = null;
  private broken = false;
  private asleep = false;
  private readonly clips = new Map<ClipId, Clip>();
  private readonly flows = new Map<string, Flow>();
  private readonly hums = new Map<object, Hum>();
  private readonly echoes = new Map<PlaceId, { wet: number; buffer: AudioBuffer } | null>();
  private readonly ask: (a: Ask) => void;
  private ids = 0;
  private sounding = 0;
  private volumes = { music: 1, effects: 1, on: true };
  private tuneNow: TuneId | null = null;
  private placeNow: PlaceId | null = null;
  private tense = 0;
  private cut = 20000;
  private level = 1;

  constructor() {
    this.broken = !('AudioContext' in globalThis);
    this.ask = this.broken ? () => {} : this.hire(t => this.got(t));
    this.ask({ ask: 'clips' });
  }

  /** The studio works in a thread of its own. Where that is not possible it works here, a little at a time. */
  private hire(tell: (t: Tell) => void) {
    const said: Ask[] = [];
    let send: (a: Ask) => void = a => void said.push(a), here = false;
    const stay = () => {
      if (here) return;
      here = true;
      send = a => void said.push(a);
      import('./studio').then(({ Studio }) => { const s = new Studio(tell, 25); send = a => s.hear(a); said.splice(0).forEach(send); }, () => { this.broken = true; });
    };
    try {
      const w = new Worker(new URL('./worker.ts', import.meta.url), { type: 'module' });
      let well = false;
      w.onmessage = (e: MessageEvent<Tell>) => { if (here) return; if (!well) { well = true; said.length = 0; } tell(e.data); };
      w.onerror = () => { if (!well) { w.terminate(); stay(); } }; // it did not even start
      send = a => { if (!well) said.push(a); w.postMessage(a); };
    } catch { stay(); }
    return (a: Ask) => send(a);
  }

  // --- the browser -------------------------------------------------------------------
  /** Browsers stay silent until the player has pressed something: call this whenever they do. */
  wake() {
    const slept = this.asleep;
    this.asleep = false;
    if (this.broken) return;
    try { this.desk ??= this.open(); } catch { this.broken = true; return; } // no sound here at all
    const { ctx } = this.desk;
    if (ctx.state !== 'running') void ctx.resume().catch(() => {});
    if (slept) this.master();
  }
  /** Somebody is back. */
  rouse() { if (this.desk && this.asleep) this.wake(); }
  /** Nobody is listening. */
  sleep() {
    const { desk } = this;
    if (this.asleep || !desk) return;
    this.asleep = true;
    this.master();
    setTimeout(() => { if (this.asleep && desk.ctx.state === 'running') void desk.ctx.suspend().catch(() => {}); }, 150);
  }
  private master() { this.ease(this.desk!.all.gain, this.volumes.on && !this.asleep ? TRIM : 0, 0.025); }
  /** The browser still waits for a key or a click. */
  get blocked() { return !!this.desk && this.desk.ctx.state !== 'running' && !this.asleep; }
  private get running() { return this.desk?.ctx.state === 'running' ? this.desk : null; }

  private open(): Desk {
    const ctx = new AudioContext({ latencyHint: 'interactive' }), to = (next: AudioNode, gain = 1) => { const g = new GainNode(ctx, { gain }); g.connect(next); return g; };
    // Whatever comes together, it never gets too loud.
    const guard = new DynamicsCompressorNode(ctx, { threshold: -9, knee: 8, ratio: 9, attack: 0.002, release: 0.17 });
    guard.connect(ctx.destination);
    const { music: m, effects: e, on } = this.volumes, all = to(guard, on ? TRIM : 0), music = to(all, m), effects = to(all, e), dip = to(music, this.level);
    const mood = new BiquadFilterNode(ctx, { type: 'lowpass', frequency: this.cut, Q: -3 });
    mood.connect(dip);
    return { ctx, all, music, effects, dip, mood, hot: to(mood, this.tense), air: to(effects, AIR), send: new GainNode(ctx), walls: [] };
  }

  /** How loud: 1 is as it was made. */
  volume(music: number, effects: number, on: boolean) {
    this.volumes = { music, effects, on };
    if (!this.desk) return;
    this.ease(this.desk.music.gain, music, 0.03); this.ease(this.desk.effects.gain, effects, 0.03); this.master();
  }
  private ease(p: AudioParam, to: number, seconds: number) { p.setTargetAtTime(to, this.desk!.ctx.currentTime, seconds); }

  private got(t: Tell) {
    if (t.got === 'clip') {
      const buffer = new AudioBuffer({ length: t.data.length, numberOfChannels: 1, sampleRate: 44100 }), clip = this.clips.get(t.id);
      buffer.copyToChannel(t.data, 0);
      if (clip) clip.takes.push(buffer); else this.clips.set(t.id, { loop: t.loop, takes: [buffer], take: 0, last: -1 });
    } else if (t.got === 'echo') {
      this.echoes.set(t.place, { wet: t.wet, buffer: this.stereo(t.data[0], t.data[1]) });
      if (t.place === this.placeNow) this.walls(t.place);
    } else for (const f of this.flows.values()) if (f.id === t.id) { this.lay(f, t.data); break; }
  }
  private stereo(l: Float32Array<ArrayBuffer>, r: Float32Array<ArrayBuffer>) {
    const b = new AudioBuffer({ length: l.length, numberOfChannels: 2, sampleRate: this.desk!.ctx.sampleRate });
    b.copyToChannel(l, 0); b.copyToChannel(r, 1);
    return b;
  }

  // --- effects -------------------------------------------------------------------------
  play(id: ClipId, { gain = 1, pan = 0, speed = 1, after = 0, dry = false }: How = {}) {
    const d = this.running, clip = this.clips.get(id);
    if (!d || !clip || !this.volumes.on || gain < 0.012 || this.sounding >= CROWD) return;
    const { ctx } = d, at = ctx.currentTime + after, n = clip.takes.length;
    if (Math.abs(at - clip.last) < 0.025) return; // eight pellets that hit at once make one sound
    clip.last = at;
    clip.take = n > 1 ? (clip.take + 1 + Math.floor(Math.random() * (n - 1))) % n : 0; // any but the one before
    const src = new AudioBufferSourceNode(ctx, { buffer: clip.takes[clip.take], playbackRate: speed }), g = new GainNode(ctx, { gain }), p = new StereoPannerNode(ctx, { pan });
    src.connect(g).connect(p).connect(d.effects);
    if (!dry) p.connect(d.send);
    this.sounding++;
    src.onended = () => { this.sounding--; p.disconnect(); };
    src.start(at);
  }

  /** Something that goes on for as long as this is called every frame. `key` is whatever makes the noise. */
  hum(key: object, id: ClipId, gain: number, pan = 0, speed = 1) {
    const d = this.running, clip = this.clips.get(id);
    if (!d || !clip) return;
    let h = this.hums.get(key);
    if (!h) {
      if (gain < 0.02 || this.hums.size > 16) return;
      const { ctx } = d, buffer = clip.takes[0], src = new AudioBufferSourceNode(ctx, { buffer, loop: true, playbackRate: speed }), g = new GainNode(ctx, { gain: 0 }), p = new StereoPannerNode(ctx, { pan });
      src.connect(g).connect(p).connect(d.effects); p.connect(d.send);
      src.start(ctx.currentTime, Math.random() * buffer.duration);
      this.hums.set(key, h = { src, gain: g, pan: p, seen: true, level: 0, side: pan, speed });
    }
    h.seen = true;
    if (Math.abs(gain - h.level) > 0.01) { h.level = gain; this.ease(h.gain.gain, gain, 0.05); }
    if (Math.abs(pan - h.side) > 0.02) { h.side = pan; this.ease(h.pan.pan, pan, 0.05); }
    if (Math.abs(speed - h.speed) > 0.01) { h.speed = speed; this.ease(h.src.playbackRate, speed, 0.06); }
  }

  // --- music and background --------------------------------------------------------------
  /** Which tune is played. `fresh`: it starts from the beginning, not where it was. */
  tune(id: TuneId | null, fade = 2.4, fresh = false) {
    if (id === this.tuneNow || !this.running) return;
    if (this.tuneNow) this.fade(this.tuneNow, fade);
    this.tuneNow = id;
    if (!id) return;
    if (fresh) this.drop(id);
    this.start(id, { tune: id }, fresh ? 0.02 : fade * 0.7);
  }
  /** Where the hero is: what is heard in the background, and what the walls do to every noise. */
  place(id: PlaceId | null) {
    const d = this.running;
    if (id === this.placeNow || !d) return;
    if (this.placeNow) this.fade(`air ${this.placeNow}`, id ? 3 : 1.5);
    this.placeNow = id;
    if (!id) return;
    this.start(`air ${id}`, { place: id }, 2);
    if (this.echoes.get(id)) this.walls(id);
    else if (!this.echoes.has(id)) { this.echoes.set(id, null); this.ask({ ask: 'echo', place: id, rate: d.ctx.sampleRate }); }
  }
  private walls(id: PlaceId) {
    const d = this.desk!, { ctx } = d, { wet, buffer } = this.echoes.get(id)!, last = d.walls.at(-1);
    if (last) { this.ease(last.in.gain, 0, 0.1); last.gone = ctx.currentTime + 3.5; } // what rings already rings on
    const start = new GainNode(ctx, { gain: 0 }), out = new GainNode(ctx, { gain: wet });
    d.send.connect(start).connect(new ConvolverNode(ctx, { disableNormalization: true, buffer })).connect(out).connect(d.effects);
    this.ease(start.gain, 1, 0.1);
    d.walls.push({ in: start, out, gone: Infinity });
  }
  /** 0 is calm. 1 is a fight: the drums come in. */
  tension(x: number) {
    if (!this.desk || Math.abs(x - this.tense) < 0.01) return;
    this.ease(this.desk.hot.gain, x, x > this.tense ? 0.22 : 1.3);
    this.tense = x;
  }
  /** Muffles the music above `cut` Hz, and turns it down to `level`. */
  muffle(cut: number, level: number, seconds = 0.15) {
    if (!this.desk) return;
    if (Math.abs(cut - this.cut) > 1) { this.cut = cut; this.ease(this.desk.mood.frequency, cut, seconds); }
    if (Math.abs(level - this.level) > 0.005) { this.level = level; this.ease(this.desk.dip.gain, level, seconds); }
  }

  private start(key: string, what: Pick<Flow, 'tune' | 'place'>, fade: number) {
    const { ctx, air, mood, hot } = this.desk!;
    let f = this.flows.get(key);
    if (!f) {
      const way = (to: AudioNode) => { const g = new GainNode(ctx, { gain: 0 }); g.connect(to); return g; };
      this.flows.set(key, f = { id: ++this.ids, ...what, ways: what.tune ? [way(mood), way(hot)] : [way(air)], on: true, until: 0, asked: 0, gone: 0, playing: new Set() });
    }
    f.on = true; f.gone = Infinity;
    for (const g of f.ways) this.ease(g.gain, 1, fade / 3);
  }
  private fade(key: string, seconds: number) {
    const f = this.flows.get(key);
    if (!f?.on) return;
    f.on = false; f.gone = this.desk!.ctx.currentTime + seconds * 1.7;
    for (const g of f.ways) this.ease(g.gain, 0, seconds / 3);
  }
  private drop(key: string) {
    const f = this.flows.get(key);
    if (!f) return;
    this.hush(f);
    for (const g of f.ways) g.disconnect();
    this.flows.delete(key);
    this.ask({ ask: 'drop', id: f.id });
  }
  private hush(f: Flow) { for (const s of f.playing) s.stop(); f.playing.clear(); f.until = 0; }

  /** A block has arrived: put it behind the last one. */
  private lay(f: Flow, data: Float32Array<ArrayBuffer>[]) {
    f.asked--;
    const { ctx } = this.desk!, now = ctx.currentTime;
    if (now > f.gone) return;
    const { sampleRate: rate } = ctx, start = Math.ceil(Math.max(f.until, now + 0.03) * rate - 0.01) / rate; // on a whole sample. Late: a gap is better than a mess
    f.ways.forEach((way, i) => {
      const src = new AudioBufferSourceNode(ctx, { buffer: this.stereo(data[2 * i], data[2 * i + 1]) });
      src.connect(way);
      src.onended = () => { f.playing.delete(src); src.disconnect(); };
      src.start(start);
      f.playing.add(src);
    });
    f.until = start + (data[0].length - LAP) / rate;
  }

  /** Every frame. */
  tick() {
    const d = this.running;
    if (!d) return;
    const now = d.ctx.currentTime;
    if (now > (d.walls[0]?.gone ?? Infinity)) { const old = d.walls.shift()!; d.send.disconnect(old.in); old.out.disconnect(); }
    for (const f of this.flows.values()) {
      if (now > f.gone) { if (f.playing.size) this.hush(f); continue; }
      for (; Math.max(f.until, now) + f.asked * BLOCK < now + AHEAD; f.asked++) this.ask({ ask: 'more', id: f.id, tune: f.tune, place: f.place, rate: d.ctx.sampleRate });
    }
    for (const [key, h] of this.hums) {
      if (h.seen) { h.seen = false; continue; }
      this.hums.delete(key);
      this.ease(h.gain.gain, 0, 0.07);
      h.src.onended = () => h.pan.disconnect();
      h.src.stop(now + 0.5);
    }
  }
}
