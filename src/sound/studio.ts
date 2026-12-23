// Makes all sound, away from the game: in a worker (worker.ts), or bit by bit beside the game where there is none.
import { Air, PLACES, type PlaceId } from './air';
import { Band } from './band';
import { CLIPS, loops, makeClip, takes, type ClipId } from './clips';
import { Room } from './dsp';
import { BLOCK, LAP, type Ask, type Tell } from './orders';
import { TUNES } from './tunes';

interface Endless { next(n: number): Float32Array[]; over?: Float32Array[] }
/** The effects that are needed first. */
const FIRST: ClipId[] = ['pick', 'ok', 'step-stone', 'jump', 'land', 'swing1', 'swing2', 'swing3', 'dodge', 'paper'];

export class Studio {
  private readonly tell: (t: Tell, give: ArrayBuffer[]) => void; private readonly rest: number;
  private readonly soon: (() => void)[] = []; private readonly later: (() => void)[] = []; private readonly live = new Map<number, Endless>();
  private busy = false;
  /** `rest`: ms it leaves to others between two pieces of work. */
  constructor(tell: (t: Tell, give: ArrayBuffer[]) => void, rest = 0) { this.tell = tell; this.rest = rest; }

  hear(a: Ask) {
    if (a.ask === 'drop') this.live.delete(a.id);
    else if (a.ask === 'more') this.soon.push(() => this.block(a));
    else if (a.ask === 'echo') this.later.unshift(() => this.echo(a.place, a.rate));
    else {
      const rest = (Object.keys(CLIPS) as ClipId[]).filter(id => !FIRST.includes(id) && !id.startsWith('d-')); // drums are only played by the band
      for (const id of [...FIRST, ...rest]) for (let i = 0; i < takes(id); i++) this.later.push(() => { const data = makeClip(id, i); this.tell({ got: 'clip', id, loop: loops(id), data }, [data.buffer]); });
    }
    void this.work();
  }
  private async work() {
    if (this.busy) return;
    this.busy = true;
    for (let t = performance.now(), job; (job = this.soon.shift() ?? this.later.shift());) {
      job();
      if (performance.now() - t > 12) { await new Promise(r => setTimeout(r, this.rest)); t = performance.now(); } // hear what else is wanted
    }
    this.busy = false;
  }

  private block({ id, tune, place, rate }: Extract<Ask, { ask: 'more' }>) {
    let e = this.live.get(id);
    if (!e) {
      if (tune) e = new Band(TUNES[tune], rate, id + 11);
      else { const air = new Air(PLACES[place!], rate, id + 5); e = { next: n => air.run(n) }; }
      this.live.set(id, e);
    }
    const n = Math.round(BLOCK * rate), over = e.over ?? e.next(LAP), fresh = e.next(n);
    const data = fresh.map((d, k) => { // what is left of the last block, and this one, which leaves something, too
      const out = new Float32Array(n + LAP);
      out.set(over[k]); out.set(d, LAP);
      for (let i = 0; i < LAP; i++) { const up = (i + 0.5) / LAP; out[i] *= up; out[n + LAP - 1 - i] *= up; }
      return out;
    });
    e.over = fresh.map(d => d.slice(n - LAP));
    this.tell({ got: 'block', id, data }, data.map(d => d.buffer));
  }
  private echo(place: PlaceId, rate: number) {
    const [seconds, size, dark] = PLACES[place].room, n = Math.round(seconds * 0.8 * rate), clap = new Float32Array(n), data = [new Float32Array(n), new Float32Array(n)];
    clap[0] = 1;
    new Room(rate, seconds, size, dark).run(clap, clap, data[0], data[1], n);
    let sum = 0;
    for (const d of data) for (const x of d) sum += x * x / 2;
    for (const d of data) for (let i = 0; i < n; i++) d[i] *= Math.min(1, (n - i) / (0.2 * n)) / Math.sqrt(sum); // as loud as what goes in
    this.tell({ got: 'echo', place, wet: PLACES[place].echo, data }, data.map(d => d.buffer));
  }
}
