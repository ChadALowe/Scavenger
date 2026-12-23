// The music. One theme goes through all of it: three steps up and a leap, first in minor, at the end in major.
import { pitch, type Dice } from './dsp';
import type { Part, Play, Tune } from './band';

// --- how it is written down ----------------------------------------------------------
type Line = [beat: number, note: number, beats: number][][];
/** "D4:1.5 E4:.5 | F4:2": notes and their beats, bar by bar. "-" is a rest. */
const sing = (text: string): Line => text.split('|').map(bar => {
  let beat = 0;
  return bar.trim().split(/\s+/).flatMap(w => { const [name, len = '1'] = w.split(':'), at = beat; beat += Number(len); return name === '-' ? [] : [[at, pitch(name), Number(len)] as [number, number, number]]; });
});
/** Plays bar `bar` of a melody. Four bars are one breath: it swells and falls. */
const line = (play: Play, part: string, notes: Line, bar: number, power: number, up = 0) => { for (const [at, note, len] of notes[bar] ?? []) play(part, at, note + up, len, power * (0.88 + 0.2 * Math.sin(Math.PI * (bar % 4 + at / 4) / 4)) * (at % 1 ? 0.92 : 1)); };

interface Chord { bass: number; tones: number[] }
/** Root, third and fifth, and what is added. */
const KINDS: Record<string, number[]> = { '': [0, 4, 7], m: [0, 3, 7], 5: [0, 7, 7], 7: [0, 4, 7, 10], m7: [0, 3, 7, 10], M7: [4, 7, 7, 11], m9: [0, 3, 7, 2], 6: [0, 4, 7, 9] }; // M7: the root would grate, the bass has it
const chords = (text: string) => text.trim().split(/\s+/).map((name): Chord => {
  const [, root, kind, low = root] = /^([A-G][#b]?)([^/]*)(?:\/(.+))?$/.exec(name)!, r = pitch(`${root}4`) % 12;
  return { bass: pitch(`${low}4`) % 12, tones: KINDS[kind].map(t => (r + t) % 12) };
});
const above = (tone: number, low: number) => low + ((tone - low) % 12 + 12) % 12;
/** The notes of a chord within the octave above `low`, so that hands hardly move from one to the next. */
const near = (c: Chord, low: number) => [...new Set(c.tones.map(t => above(t, low)))].sort((a, b) => a - b);
/** Bass, fifth and tenth: low chords have to be wide, or they are mud. */
const wide = (c: Chord, low: number) => { const root = above(c.bass, low), five = above(c.tones[2], root + 3); return [root, five, above(c.tones[1], five + 1)]; };
/** Bass and two octaves of the chord over it: what the fingers of a hand find. */
const hand = (c: Chord, low: number) => [above(c.bass, low), ...near(c, low + 12), ...near(c, low + 24)];
/** A pattern of fingers over a bar. `hold`: beats each note rings, otherwise to the end of the bar. */
const pick = (play: Play, part: string, notes: number[], pattern: string, beats: number, power: number, hold?: number) => [...pattern].forEach((f, i, all) => {
  if (f === '.') return;
  const at = i * beats / all.length;
  play(part, at, notes[Math.min(Number(f), notes.length - 1)], Math.min(hold ?? 99, beats - at + (hold ? 0.25 : 0)), power * (i ? f === '0' ? 0.9 : 0.78 : 1));
});
const block = (play: Play, part: string, notes: number[], at: number, beats: number, power: number, roll = 0) => notes.forEach((n, i) => play(part, at + i * roll, n, beats, power));
/** A pattern of a drum over a bar: x is a hit, X a hard one, o a soft one. */
const beat = (play: Play, part: string, drum: string, pattern: string, beats: number, power = 0.7) => [...pattern].forEach((h, i, all) => { if (h !== '.') play(part, i * beats / all.length, drum, 1, power * (h === 'X' ? 1.25 : h === 'o' ? 0.5 : 0.9)); });
const one = <T>(rnd: Dice, list: readonly T[]) => list[Math.floor(rnd() * list.length)];

// --- the theme -------------------------------------------------------------------------
const THEME = sing('D4:1.5 E4:.5 F4:2 | A4:3 G4 | E4:1.5 F4:.5 G4:2 | D4:4 | D4:1.5 E4:.5 F4 A4 | C5:3 A4 | Bb4:1.5 A4:.5 G4:2 | A4:2 E4:2');
const ANSWER = sing('D5:1.5 C5:.5 Bb4:2 | C5:1.5 Bb4:.5 G4:2 | A4:2 F4 D4 | A4:1.5 G4:.5 F4 C4 | Bb4:1.5 A4:.5 G4 D4 | A4:2 F4:2 | G4 Bb4 A4 C#5 | D5:4');
/** The waltz of the hotel. Its guest dances to it as well, but much faster. */
const FIRST = chords('Dm Dm/C# Dm/C G/B Bb F/A Gm A7 Dm Dm/C# Dm/C G/B Bb Gm A7 Dm'), SECOND = chords('F C/E Dm A/C# Bb F/A Gm C7 F C/E Dm D7/F# Gm Dm/A A7 Dm');
const TUNE = sing('D5:1.5 E5:.5 F5 | A5:2 G5 | F5:1.5 E5:.5 D5 | B4:2 D5 | D5:1.5 C5:.5 Bb4 | A4:2 C5 | Bb4:1.5 A4:.5 G4 | A4:2 C#5 | D5:1.5 E5:.5 F5 | A5:2 G5 | F5 A5 D6 | B5:2 G5 | D5 F5 Bb5 | Bb5:1.5 A5:.5 G5 | E5 G5 C#5 | D5:3');
const SONG = sing('A4:2 C5 | G4:3 | F4:2 A4 | E4:3 | D5:2 F5 | C5:3 | Bb4 A4 G4 | G4:2 Bb4 | A4:2 F5 | E5:2 C5 | D5:2 A4 | C5:3 | Bb4:2 D5 | F5:2 D5 | E5 D5 C#5 | D5:3'), HIGH = sing('F5:3 | E5:3 | F5:3 | G5:3 | F5:3 | C5:3 | D5:3 | E5:3 | F5:3 | E5:3 | F5:3 | D5:3 | F5:3 | D5:3 | C#5:3 | D5:3');
const VERSE = chords('Dm F C G Dm F Gm A'), TURN = chords('Bb C Dm F/A Gm Dm/F A Dm');

const kit = (gain: number, more: Partial<Part> = {}): Part => ({ play: 'kit', gain, send: 0.16, ...more });
const hot = (gain: number, more: Partial<Part> = {}): Part => ({ ...kit(gain, more), hot: true });

export const TUNES = {
  /** The story at the start: somebody tells it, late, at a piano. */
  tale: {
    bpm: 60, beats: 4, room: [4.4, 1.15, 4200], gain: 2.5, bars: 28, from: 4,
    band: {
      piano: { play: 'piano', gain: -4, send: 0.4 }, left: { play: 'piano', gain: -5.5, send: 0.35, pan: -0.15 }, drone: { play: 'drone', gain: -16.5, send: 0.3 },
      reed: { play: 'reed', gain: -20, send: 0.4 }, cello: { play: 'cello', gain: -10, send: 0.5, pan: 0.25 }, guitar: { play: 'guitar', gain: -6.5, send: 0.3, body: true, pan: -0.3 }, bell: { play: 'bell', gain: -7, send: 0.7, pan: 0.4 },
    },
    write(n, play, rnd) {
      if (n < 4) {
        if (!n) { play('drone', 0, 'D2', 15, 0.7); play('drone', 0.5, 'A2', 14, 0.6); play('left', 0, 'D2', 8, 0.5); }
        if (n === 1) { play('piano', 0, 'A4', 2, 0.4); play('piano', 2, 'D5', 6, 0.45); }
        if (n === 2) { play('reed', 0, 'D3', 8, 0.4); play('reed', 1, 'A3', 7, 0.35); play('left', 0, 'D2', 8, 0.45); }
        if (n === 3) { play('piano', 0, 'F5', 2, 0.4); play('piano', 2, 'E5', 2, 0.35); }
        return;
      }
      const part = Math.floor((n - 4) / 8), i = (n - 4) % 8, c = (part === 1 ? TURN : VERSE)[i];
      if (part === 0) { line(play, 'piano', THEME, i, 0.55, 12); pick(play, 'left', hand(c, 38), '0.2.3...', 4, 0.42); }
      if (part === 1) { line(play, 'cello', ANSWER, i, 0.6); pick(play, 'left', hand(c, 38), one(rnd, ['0.2.3.2.', '0.2.4.3.', '0.3.2.4.']), 4, 0.4); if (i % 4 === 3) play('bell', 2, near(c, 81)[1], 2, 0.4); }
      if (part === 2) { line(play, 'piano', THEME, i, 0.6, 12); line(play, 'cello', THEME, i, 0.38, -12); pick(play, 'guitar', hand(c, 38), '03142413', 4, 0.42); }
      if (part) block(play, 'reed', near(c, 57), 0, 3.9, 0.35);
      if (i % 2 === 0) play('drone', 0, 'D2', 7.8, 0.5);
    },
  },

  /** Under the ground: a few notes, and a long time to listen to them die away. */
  metro: {
    bpm: 58, beats: 4, room: [6.5, 1.5, 3300], gain: 2, bars: 32, from: 0,
    band: {
      piano: { play: 'piano', gain: -1.5, send: 0.55, echo: [0.75, 0.32] }, low: { play: 'piano', gain: -6.5, send: 0.4 }, drone: { play: 'drone', gain: -16.5, send: 0.3 }, glow: { play: 'choir', gain: -21.5, send: 0.8 },
      saw: { play: 'saw', gain: -11.5, send: 0.9, pan: 0.3 }, heart: kit(-4, { send: 0.3 }), drip: { play: 'bell', gain: -5, send: 0.9, pan: -0.5, loose: 160 },
      war: hot(-4.5), pipes: hot(0.5, { pan: 0.35 }), ticks: hot(3.5, { pan: -0.4 }), run: { play: 'muted', gain: -4.5, hot: true, send: 0.2, body: true }, bows: { play: 'bows', gain: -12, hot: true, send: 0.35 },
    },
    write(n, play, rnd) {
      const i = n % 8, c = chords('Dm9 Dm9 BbM7/D BbM7/D Gm/D Gm/D Am7/D Dm9')[i];
      if (n % 2 === 0) { play('drone', 0, 'D2', 8.5, 0.7); play('drone', 0, i === 4 ? 'G2' : 'A2', 8.5, 0.5); play('drone', 1, 'D3', 6, 0.35); }
      const said = [sing('D4:1.5 E4:.5 F4:4'), sing('- A3 D4 E4'), sing('F4:1.5 E4:.5 C4:4'), sing('A4:1.5 G4:.5 E4:4'), sing('- - D4:.5 E4:.5 A4:3'), sing('C5:2 A4 F4'), sing('- D5:3 A4')], sad = [sing('Bb4:1.5 A4:.5 G4:4'), sing('D5:2 Bb4:4'), sing('- G4 A4 Bb4:4')];
      if (n % 2 === 0 && (n % 8 !== 6 || n > 15)) line(play, 'piano', n % 16 === 0 ? said[0] : one(rnd, i === 4 ? sad : said), 0, 0.5, n > 15 && rnd() < 0.4 ? 12 : 0);
      if (n % 4 === 3) block(play, 'low', wide(c, 45), 0, 4, 0.35, 0.06);
      if (n % 4 === 0) play('low', 0, 'D2', 8, 0.5);
      if (n % 8 === 4) block(play, 'glow', near(c, 69), 0, 9, 0.5);
      if (n === 18 || n === 26) line(play, 'saw', sing('F5:3 E5:5'), 0, 0.5);
      if (n > 7) { play('heart', 0, 'd-taiko', 1, 0.4); play('heart', 0.36, 'd-taiko', 1, 0.24); }
      if (rnd() < 0.5) play('drip', Math.floor(rnd() * 8) / 2, near(c, 81)[Math.floor(rnd() * 3)], 2, 0.3);
      beat(play, 'war', 'd-taiko', one(rnd, ['X...x.x.X..x..x.', 'X..x..x.X...x.xx']), 4, 0.72); beat(play, 'war', 'd-barrel', i % 4 === 3 ? '....x..x..x.xxxX' : '....x.......x..o', 4, 0.6);
      beat(play, 'pipes', 'd-pipe', one(rnd, ['..x...x...o.x...', '..x..o....x..x..']), 4, 0.6); beat(play, 'ticks', 'd-tick', 'xoxoxoxoxoxoxoxo', 4, 0.7);
      pick(play, 'run', [38, 41, 40, 45, 50], i % 2 ? '0.000.0.1.0.2.00' : '0.000.0.0.3.4.00', 4, 0.8, 0.3);
      if (i % 2 === 0) for (const at of [0, 1.5, 3]) block(play, 'bows', near(c, 62), at, 0.3, 0.65);
    },
  },

  /** The road, in daylight: two guitars, and scrap to beat time on. */
  street: {
    bpm: 92, beats: 4, room: [1.9, 0.8, 5200], gain: 0, bars: 46, from: 2,
    band: {
      guitar: { play: 'guitar', gain: -7, send: 0.16, body: true, pan: -0.28 }, lead: { play: 'lead', gain: -2.5, send: 0.26, body: true, pan: 0.22, echo: [0.75, 0.16] }, bass: { play: 'upright', gain: -6, send: 0.05 },
      reed: { play: 'reed', gain: -19.5, send: 0.3, pan: 0.1 }, cello: { play: 'cello', gain: -11, send: 0.4, pan: 0.15 }, shake: kit(0, { pan: 0.4, send: 0.1 }), drum: kit(-8), brush: kit(-5.5, { pan: -0.2 }), pipe: kit(-3, { pan: 0.5, send: 0.4 }),
      war: hot(-5.5), barrel: hot(-8, { pan: -0.3 }), rush: hot(-0.5, { pan: 0.35 }), drive: { play: 'muted', gain: -5, hot: true, send: 0.1, body: true }, bows: { play: 'bows', gain: -11.5, hot: true, send: 0.25 },
    },
    write(n, play, rnd) {
      const FAR = chords('Dm Bb F C Dm Bb F A'), OVER = sing('A4:4 | D5:3 C5 | C5:4 | G4:4 | F4:3 G4 | Bb4:4 | A4:4 | E4:4');
      const k = n - 6, part = k < 0 ? -1 : Math.floor(k / 8), i = k < 0 ? 0 : k % 8, c = k < 0 ? VERSE[n % 4 === 3 ? 3 : 0] : [VERSE, TURN, FAR, VERSE, TURN][part][i];
      pick(play, 'guitar', hand(c, 38), k < 0 || !i ? '03140314' : one(rnd, ['03140314', '03142413', '0.341.34', '04130324']), 4, 0.6);
      if (part === 0 || part === 3) line(play, part ? 'cello' : 'lead', THEME, i, part ? 0.62 : 0.78);
      if (part === 3) line(play, 'lead', THEME, i, 0.5, 12);
      if (part === 1 || part === 4) line(play, 'lead', ANSWER, i, 0.8);
      if (part === 2) line(play, 'cello', OVER, i, 0.55);
      if (part === 1 || part === 2 || part === 4) block(play, 'reed', near(c, 57), 0, 3.9, 0.4);
      if (k >= -2) {
        const low = above(c.bass, 38), five = above((c.tones[2]), low);
        play('bass', 0, low, 1.6, 0.75);
        if (rnd() < 0.8) play('bass', 2.5, five - (five > 48 ? 12 : 0), 0.5, 0.5);
        play('bass', 3, low, 0.9, 0.6);
        beat(play, 'shake', 'd-shake', 'o.x.o.x.o.x.o.xo', 4, 0.6);
      }
      if (part >= 1 && part !== 2) { beat(play, 'drum', 'd-kick', i % 4 === 3 ? 'x.....x.x..x....' : 'x.....x.x.......', 4, 0.6); beat(play, 'brush', 'd-brush', '....x.......x...', 4, 0.8); if (rnd() < 0.35) play('pipe', one(rnd, [1.5, 3.5]), 'd-pipe', 1, 0.45); }
      const end = (n - 6) % 4 === 3;
      beat(play, 'war', 'd-taiko', end ? 'X..x..x.X.x.xxXx' : one(rnd, ['X..x..x...x.x...', 'X..x..x.X..x..x.']), 4, 0.75); beat(play, 'barrel', 'd-barrel', end ? '....X..x....X.xx' : '....X..o....X...', 4, 0.75);
      beat(play, 'rush', 'd-shake', 'xoxoxoxoxoxoxoxo', 4, 0.75); if (end) beat(play, 'rush', 'd-tom', '..........x.xxx.', 4, 0.6);
      pick(play, 'drive', hand(c, 38), '0.00.00.0.00.0.0', 4, 0.8, 0.22);
      for (const at of n % 2 ? [0, 1.5] : [0, 1.5, 3]) block(play, 'bows', near(c, 62), at, 0.3, 0.62);
    },
  },

  /** A waltz in a ballroom where nobody has danced for a long time. */
  hotel: {
    bpm: 104, beats: 3, room: [3.1, 1.2, 4000], gain: 0.5, bars: 60, from: 4,
    band: {
      box: { play: 'box', gain: 1, send: 0.42, pan: 0.2, worn: 16 }, piano: { play: 'piano', gain: -13, send: 0.3, pan: -0.2, worn: 20 }, low: { play: 'piano', gain: -5.5, send: 0.25, pan: -0.1, worn: 14 },
      strings: { play: 'strings', gain: -20.5, send: 0.5 }, saw: { play: 'saw', gain: -11, send: 0.6, pan: -0.3 }, cello: { play: 'cello', gain: -10, send: 0.45, pan: 0.2 },
      war: hot(-6.5), toms: hot(-4.5, { pan: 0.3 }), ticks: hot(1, { pan: -0.4 }), bows: { play: 'bows', gain: -5.5, hot: true, send: 0.3 }, brass: { play: 'brass', gain: -16, hot: true, send: 0.4 },
    },
    write(n, play, rnd) {
      const k = n - 4, part = k < 0 ? -1 : Math.floor(k / 16), i = k < 0 ? 0 : k % 16, c = k < 0 ? FIRST[0] : (part === 2 ? SECOND : FIRST)[i];
      if (k < 0) { pick(play, 'box', hand(c, 62), n % 2 ? '456' : '465', 3, 0.35, 1.5); if (n > 1) play('low', 0, 'D2', 2.5, 0.4); if (n > 1) return; }
      if (k >= 0) {
        play('low', 0, above(c.bass, 38), 2.6, 0.5);
        for (const at of [1, 2]) block(play, 'piano', near(c, 57).slice(-3), at, 0.55, at === 1 ? 0.38 : 0.3, 0.02);
        if (part !== 2) line(play, 'box', TUNE, i, part === 3 ? 0.5 : 0.62); else { line(play, 'cello', SONG, i, 0.55); pick(play, 'box', hand(c, 62), '.4.5.6', 3, 0.3, 1); }
        if (part) block(play, 'strings', near(c, 57), 0, 2.9, 0.4);
        if (part === 1) line(play, 'saw', HIGH, i, 0.5);
      }
      const end = i % 4 === 3;
      beat(play, 'war', 'd-taiko', end ? 'X..xxx' : one(rnd, ['X..x..', 'X..x.x']), 3, 0.75); beat(play, 'toms', 'd-tom', end ? '..x.xx' : '..x.x.', 3, 0.6); beat(play, 'ticks', 'd-pipe', '..o..x', 3, 0.5); beat(play, 'ticks', 'd-tick', 'xoxoxo', 3, 0.7);
      pick(play, 'bows', hand(c, 38), one(rnd, ['0.2.3.', '012321', '0.2323']), 3, 0.75, 0.3); if (i % 4 === 0) block(play, 'brass', wide(c, 45).slice(0, 2), 0, 2.6, 0.6);
    },
  },

  /** Somebody does dance in the ballroom: the same waltz, much too fast, with claws for castanets. */
  guest: {
    bpm: 178, beats: 3, room: [2.5, 1.1, 4600], gain: 1.5, bars: 60, from: 4,
    band: {
      box: { play: 'box', gain: -1, send: 0.34, pan: 0.25, worn: 24 }, low: { play: 'piano', gain: -8, send: 0.14, pan: -0.1, worn: 12 }, piano: { play: 'piano', gain: -14, send: 0.2, pan: -0.25, worn: 18 },
      bows: { play: 'bows', gain: -7.5, send: 0.25, pan: 0.2 }, brass: { play: 'brass', gain: -10, send: 0.35 }, glass: { play: 'bell', gain: -6, send: 0.7, pan: 0.45 },
      war: kit(-9), toms: kit(-4.5, { pan: 0.3 }), claws: kit(0, { pan: -0.4, send: 0.3 }), crash: kit(-6, { send: 0.4 }),
      fury: hot(-6), sheet: hot(-6.5, { pan: -0.15 }), high: { play: 'bows', gain: -7.5, hot: true, send: 0.3, pan: -0.3 }, over: { play: 'grit', gain: -14, hot: true, send: 0.12, drive: 2.5 },
    },
    write(n, play, rnd) {
      const k = n - 4, part = k < 0 ? -1 : k < 16 ? 0 : k < 32 ? 1 : k < 48 ? 2 : 3, i = k < 0 ? n : k % 16, slip = part === 2 ? 1 : 0; // the third time the record slips by half a tone
      const up = (c: Chord): Chord => ({ bass: (c.bass + slip) % 12, tones: c.tones.map(t => (t + slip) % 12) }), c = up(k < 0 ? FIRST[0] : (part === 1 ? SECOND : FIRST)[i]);
      const turn = i % 8 === 6 || i % 8 === 7, last = i % 8 === 7; // two bars of three become three of two: everybody stumbles
      beat(play, 'war', 'd-taiko', turn ? last ? '..X...' : 'X...X.' : i % 2 ? 'X...o.' : 'X..o..', 3, 0.72); beat(play, 'toms', 'd-tom', turn ? last ? '....xx' : '..x...' : one(rnd, ['..x.x.', '..x.xx', '..x.o.']), 3, 0.55);
      beat(play, 'claws', 'd-block', part === 3 ? one(rnd, ['x.xxx.xxx.xx', 'xxx.xxx.xxx.', 'x..xx.xxxxxx']) : one(rnd, ['....x...x...', '....xxx.x...', '....x...xxx.', '..xxx...x.x.']), 3, 0.6);
      if (i % 8 === 0) play('crash', 0, 'd-crash', 3, k < 0 || i ? 0.55 : 0.8);
      if (k < 0) { pick(play, 'low', hand(c, 38), '0.....', 3, 0.7, 2); if (n > 1) for (const at of [1, 2]) block(play, 'piano', near(c, 57), at, 0.4, 0.5); if (n === 3) pick(play, 'box', [74, 76, 77, 79, 81, 82, 85], '.0123456', 3, 0.5, 0.8); return; }
      play('low', 0, above(c.bass, 38), turn ? 1.8 : 0.9, 0.7);
      if (!turn) for (const at of [1, 2]) block(play, 'piano', near(c, 57), at, 0.35, at === 1 ? 0.55 : 0.45); else for (const at of last ? [1] : [0, 2]) { block(play, 'piano', near(c, 57), at, 0.8, 0.62); play('low', at, above(c.bass, 38), 0.9, 0.7); }
      if (part === 0 || part === 2) { line(play, 'box', TUNE, i, 0.66, slip); pick(play, 'bows', hand(c, 50), one(rnd, ['0.2.3.', '0.2323']), 3, 0.6, 0.22); }
      if (part === 1) { line(play, 'brass', SONG, i, 0.66); pick(play, 'box', hand(c, 62), one(rnd, ['.4.5.6', '456465', '4.5.6.']), 3, 0.4, 0.8); }
      if (part === 2) line(play, 'brass', SONG.map((_, b) => [[0, near(up(FIRST[b]), 57)[b % 2 ? 1 : 0], 2.8]]), i, 0.55);
      if (part === 3) { if (i % 4 === 0) block(play, 'brass', [50, 56, 62], 0, 0.6, 0.75); if (i % 4 === 2) block(play, 'brass', [51, 57, 63], 1, 1.6, 0.7); if (i > 7) line(play, 'box', TUNE, i, 0.6, 12); pick(play, 'bows', [50, 51, 53, 56, 57], i % 2 ? '012343' : '0.1.0.', 3, 0.66, 0.22); }
      if (rnd() < 0.5) play('glass', Math.floor(rnd() * 6) / 2, one(rnd, near(c, 86)), 2, 0.32);
      beat(play, 'fury', 'd-kick', turn ? last ? '..x...' : 'x...x.' : 'x..x..', 3, 0.7); beat(play, 'fury', 'd-taiko', last ? 'x.xxxx' : 'x.xx.x', 3, 0.6); beat(play, 'sheet', 'd-sheet', turn ? last ? '..X.xx' : 'X...X.' : '..x.x.', 3, 0.7);
      pick(play, 'high', hand(c, 62), i % 2 ? '123454321234' : '121312141213', 3, 0.66, 0.14); pick(play, 'over', [above(c.bass, 38), above(c.bass, 38) + 12], turn ? last ? '..0...' : '0...0.' : '0.00.0', 3, 0.75, 0.24);
    },
  },

  /** High up and moving: the rhythm of wheels that no longer roll here. */
  line: {
    bpm: 124, beats: 4, room: [2.8, 1.1, 5600], gain: 0, bars: 60, from: 4,
    band: {
      run: { play: 'runner', gain: -1, send: 0.25, pan: -0.25, echo: [0.75, 0.24], body: true }, bass: { play: 'round', gain: -10.5, send: 0.05 }, strings: { play: 'strings', gain: -19, send: 0.5 }, saw: { play: 'saw', gain: -8.5, send: 0.55, pan: 0.2, echo: [1.5, 0.22] },
      cello: { play: 'cello', gain: -11.5, send: 0.45, pan: 0.1 }, rail: kit(-6.5, { pan: -0.35 }), shake: kit(2.5, { pan: 0.4 }), kick: kit(-8.5),
      war: hot(-6.5), sheet: hot(-9.5, { pan: 0.15, send: 0.3 }), toms: hot(-5.5, { pan: -0.3 }), drive: { play: 'muted', gain: -5, hot: true, send: 0.08, body: true }, bows: { play: 'bows', gain: -12, hot: true, send: 0.25 },
    },
    write(n, play, rnd) {
      const ROAD = chords('Dm7 BbM7 F C'), REST = chords('Gm Bb Dm C/E'), LONG = sing('D5:3 E5 | F5:4 | A5:4 | - - G5:2 | C5:3 D5 | E5:4 | G5:4 | E5:2 D5:2 | D5:3 E5 | F5:2 A5:2 | D6:4 | - - C6:2 | A5:3 G5 | F5:4 | E5:4 | D5:4'), DEEP = sing('Bb4:3 A4 | G4:4 | F4:4 | - - D4:2 | A4:3 G4 | F4:4 | E4:4 | G4:4');
      const k = n - 4, part = k < 0 ? -1 : k < 16 ? 0 : k < 32 ? 1 : k < 40 ? 2 : k < 48 ? 3 : 4, i = k < 0 ? n : [k, k - 16, k - 32, k - 40, k - 48][part], c = (part === 2 ? REST : ROAD)[Math.floor(i / 2) % 4];
      if (part !== 3 || i > 3) pick(play, 'run', hand(c, 50), one(rnd, i % 4 ? ['0123123123123121', '0213213213213212', '0123123143143121'] : ['0123123123123121']), 4, part === 3 ? 0.42 : 0.58, 0.5);
      if (k >= 0 && part !== 3) { const low = above(c.bass, 38); for (let b = 0; b < 8; b++) play('bass', b / 2, b === 6 || (b === 3 && i % 2) ? low + 12 : low, 0.42, b % 2 ? 0.5 : 0.72); }
      if (k >= -2 && part !== 3) { beat(play, 'rail', 'd-rail', 'X.x.....o.x.....', 4, 0.62); beat(play, 'shake', 'd-shake', 'x.o.x.oox.o.x.oo', 4, 0.5); }
      if (part === 1 || part === 2 || part === 4) beat(play, 'kick', 'd-kick', i % 8 === 7 ? 'x.......x..x..x.' : 'x.......x.......', 4, 0.62);
      if (k >= 0 && i % 2 === 0) block(play, 'strings', near(c, part === 3 ? 62 : 57), 0, 7.6, part === 3 ? 0.6 : 0.42);
      if (part === 1) line(play, 'saw', LONG, i, 0.6); if (part === 2) line(play, 'cello', DEEP, i, 0.6); if (part === 3) line(play, 'saw', LONG, i + 8, 0.5); if (part === 4) { line(play, 'saw', LONG, i, 0.55); line(play, 'cello', LONG, i, 0.4, -12); }
      const end = i % 4 === 3;
      beat(play, 'war', 'd-kick', 'X...x...X...x.x.', 4, 0.85); beat(play, 'war', 'd-taiko', end ? 'x.....x...x.xxxx' : 'x.....x...x.....', 4, 0.6); beat(play, 'sheet', 'd-sheet', end ? '....X.......X.xx' : '....X.......X...', 4, 0.8); if (end) beat(play, 'toms', 'd-tom', '........x.xx.xx.', 4, 0.75);
      pick(play, 'drive', hand(c, 38), '0.000.000.000.00', 4, 0.8, 0.18); for (const at of [0, 0.75, 1.5, 3]) block(play, 'bows', near(c, 62), at, 0.25, 0.6);
    },
  },

  /** Warm, wet and strange: what grows here did well without us. */
  glass: {
    bpm: 63, beats: 4, room: [3.8, 1.25, 4600], gain: 2, bars: 34, from: 2,
    band: {
      kalimba: { play: 'kalimba', gain: -1, send: 0.35, pan: 0.25, echo: [0.6667, 0.2] }, marimba: { play: 'marimba', gain: -3.5, send: 0.25, pan: -0.3 }, choir: { play: 'choir', gain: -20, send: 0.6 }, bass: { play: 'round', gain: -10.5, send: 0.1 }, flute: { play: 'flute', gain: -8, send: 0.6, pan: -0.1, echo: [1, 0.2] },
      bell: { play: 'bell', gain: -6, send: 0.8, pan: 0.5, loose: 60 }, wood: kit(-1.5, { pan: 0.3, send: 0.3 }), hand: kit(-6, { pan: -0.2 }),
      war: hot(-6), hands: hot(-4, { pan: -0.25 }), slap: hot(-7, { pan: 0.3 }), rush: hot(0, { pan: 0.4 }), bows: { play: 'bows', gain: -5, hot: true, send: 0.3 },
    },
    write(n, play, rnd) {
      const GROW = chords('DM7 E/D Bm7 F#m7 GM7 A6 DM7 E/D'), AIR = sing('A5:3 G#5 | F#5:4 | B5:3 A5 | G#5:4 | F#5:3 E5 | D5:4 | C#5:2 E5:2 | C#5:4 | D5:3 F#5 | B5:4 | A5:2 F#5:2 | E5:4 | A5:3 G#5 | F#5:2 E5:2 | E5:4 | -');
      const k = n - 2, turn = k < 0 ? -1 : Math.floor(k / 16), i = k < 0 ? 0 : k % 16, c = GROW[Math.floor(i / 2)];
      pick(play, 'kalimba', hand(c, 50), k < 0 || !(i % 2) ? '1.3.2.4.3.5.' : one(rnd, ['1..4..2..5..', '.3.5.4.3.2.4', '1.3.5.4.2.3.']), 4, 0.6, 2);
      if (k >= 0) { pick(play, 'marimba', hand(c, 38), one(rnd, ['0.2.1.3.', '02130213', '0.213.2.']), 4, 0.5, 1); play('bass', 0, above(c.bass, 38), 2.4, 0.7); if (rnd() < 0.5) play('bass', 3, above(c.bass, 38), 0.8, 0.5); }
      if (k >= 0 && i % 2 === 0) block(play, 'choir', near(c, 57), 0, 7.4, 0.5);
      if (turn === 1) { line(play, 'flute', AIR, i, 0.6); beat(play, 'wood', 'd-block', one(rnd, ['x..o.xo..x.o', 'x..x..o.x..o']), 4, 0.5); beat(play, 'hand', 'd-hand', 'x.....x..o..', 4, 0.6); }
      if (rnd() < 0.4) play('bell', Math.floor(rnd() * 12) / 3, one(rnd, near(c, 86)), 2, 0.3);
      beat(play, 'war', 'd-taiko', i % 4 === 3 ? 'X..x..x.xxxx' : 'X.....x..x..', 4, 0.75); beat(play, 'hands', 'd-hand', one(rnd, ['X.xx.xX.x.xx', 'X.x.xxX.xx.x']), 4, 0.72); beat(play, 'slap', 'd-slap', '...X.....X.o', 4, 0.7); beat(play, 'rush', 'd-shake', 'xoxxoxxoxxox', 4, 0.7);
      pick(play, 'bows', [38, 44, 45, 50, 56], one(rnd, ['0.0.1.0.0.2.', '0.3.1.0.3.2.']), 4, 0.75, 0.3);
    },
  },

  /** What grows creeps, in steps of two, two and three, and the longer it lasts the higher it climbs. */
  begonias: {
    bpm: 276, beats: 7, room: [3, 1.15, 4300], gain: 0.5, bars: 44, from: 4,
    band: {
      marimba: { play: 'marimba', gain: -1.5, send: 0.2, pan: -0.28 }, kalimba: { play: 'kalimba', gain: -3.5, send: 0.3, pan: 0.3, echo: [3.5, 0.2] }, bass: { play: 'round', gain: -8, send: 0.06 }, choir: { play: 'choir', gain: -15.5, send: 0.55 },
      cello: { play: 'cello', gain: -10.5, send: 0.35, pan: 0.12 }, flute: { play: 'flute', gain: -8.5, send: 0.5, pan: -0.12 },
      war: kit(-7.5), hands: kit(-2.5, { pan: -0.25 }), slap: kit(-4, { pan: 0.3 }), rush: kit(0.5, { pan: 0.4 }), deep: kit(-7, { send: 0.35 }), crash: kit(-5, { send: 0.4 }),
      fury: hot(-6), barrel: hot(-10, { pan: 0.25 }), bows: { play: 'bows', gain: -7.5, hot: true, send: 0.3, pan: 0.2 }, over: { play: 'grit', gain: -13.5, hot: true, send: 0.12, drive: 2.5 }, saw: { play: 'saw', gain: -12, hot: true, send: 0.55, pan: -0.25 },
    },
    write(n, play, rnd) {
      const STEM = [38, 39, 42, 44, 45, 46, 49, 50, 51, 54, 56, 57], CREEP = ['0.1.0.2', '0.1.3.2', '0.4.3.1', '0.2.4.5'], VINE = sing('D4:4 Eb4:3 | F#4:7 | Eb4:4 D4:3 | A3:7 | D4:4 F#4:3 | G#4:4 A4:3 | Bb4:4 A4:3 | F#4:7'), BLOOM = sing('A5:4 Bb5:3 | A5:2 G#5:2 F#5:3 | A5:4 C#6:3 | Bb5:7 | A5:4 G#5:3 | F#5:2 Eb5:2 F#5:3 | G#5:4 Bb5:3 | A5:7');
      const k = n - 4, part = k < 0 ? -1 : Math.floor(k / 8), i = k < 0 ? n : k % 8, end = i % 4 === 3, up = part === 2 ? [0, 0, 1, 1, 3, 3, 4, 5][i] : 0, calm = part === 3;
      beat(play, 'war', 'd-taiko', k < 0 ? (n < 2 ? 'X......' : 'X.x.x..') : end ? 'X.x.xxx' : one(rnd, ['X...x..', 'X...x.x']), 7, 0.75); beat(play, 'rush', 'd-shake', 'xoxoxoo', 7, 0.62);
      if (k >= 0 || n > 1) beat(play, 'hands', 'd-hand', one(rnd, ['x.xxx.xxx.xoxo', 'x.xoxxx.x.xxxo', 'xox.x.xxxox.xx']), 7, 0.6);
      if (i === 0) play('crash', 0, 'd-crash', 7, 0.6);
      if (i % 4 === 0) play('deep', 0, 'd-deep', 7, 0.6);
      if (k < 0) { if (n > 1) pick(play, 'marimba', STEM, CREEP[n - 2], 7, 0.6, 1); return; }
      beat(play, 'slap', 'd-slap', end ? '..X.X.x' : '..x...x', 7, 0.6);
      pick(play, 'marimba', STEM.map(x => x + up + (part % 2 ? 12 : 0)), CREEP[i % 4], 7, 0.68, 1);
      if (!calm) { play('bass', 0, 38 + up, 1.7, 0.75); play('bass', 2, 38 + up, 0.9, 0.55); play('bass', 4, (end ? 39 : 38) + up, 1.7, 0.7); if (rnd() < 0.6) play('bass', 6, 45 + up, 0.8, 0.5); }
      if (part === 0 || part === 2) line(play, 'cello', VINE, i, 0.66, up);
      if (part === 1 || part === 4) { line(play, 'flute', BLOOM, i, 0.66); if (i % 2 === 0) block(play, 'choir', [57, 61, 66].map(x => x + (i % 4 ? 1 : 0)), 0, 13, 0.6); }
      if (calm) { pick(play, 'kalimba', [62, 66, 68, 69, 73, 74, 78, 80, 81], one(rnd, ['0.2.4.6.7.5.3.', '1.3.5.7.8.6.4.', '0.3.1.4.2.5.6.']), 7, 0.6, 3); if (i % 2 === 0) block(play, 'choir', [50 + i / 2, 57 + i / 2, 63 + i / 2], 0, 13, 0.66); }
      if (part === 4) line(play, 'cello', VINE, i, 0.6, -12);
      beat(play, 'fury', 'd-kick', 'x.x.x.x', 7, 0.65); beat(play, 'fury', 'd-tom', end ? 'x.xxx.xxxxxxxx' : 'x..xx..xx.x.xx', 7, 0.55); beat(play, 'barrel', 'd-barrel', end ? '..X.X.X' : '..X.X..', 7, 0.7);
      pick(play, 'bows', [62, 63, 66, 68, 69].map(x => x + up), i % 2 ? '01020103021324' : '01020103010203', 7, 0.7, 0.5); pick(play, 'over', STEM.map(x => x + up), CREEP[i % 4].replaceAll('.', '0'), 7, 0.75, 0.6);
      if (part === 1 || part === 4) line(play, 'saw', BLOOM, i, 0.55); else if (i % 2 === 0) line(play, 'saw', sing('D6:7'), 0, 0.45, i % 4 ? 1 : 0);
    },
  },

  /** Before the last gate. It is in there, and it breathes. */
  scrapyard: {
    bpm: 54, beats: 4, room: [5.2, 1.4, 3000], gain: 0, bars: 16, from: 0,
    band: { drone: { play: 'drone', gain: -14.5, send: 0.3 }, cello: { play: 'cello', gain: -10, send: 0.5 }, choir: { play: 'choir', gain: -20, send: 0.7 }, piano: { play: 'piano', gain: -10.5, send: 0.5 }, bell: { play: 'bell', gain: -5, send: 0.8, pan: 0.4 }, deep: kit(-8.5, { send: 0.4 }), far: kit(-11, { send: 0.8, pan: -0.5, loose: 120 }), war: hot(-6.5) },
    write(n, play, rnd) {
      const LOW = sing('- - D3:2 | Eb3:3 D3 | - | - | - - F3:2 | Eb3:2 D3:2 | A2:4 | - | - - D3:2 | Eb3 F3 Ab3:2 | G3:4 | - | F3:3 Eb3 | D3:4 | - | -');
      if (n % 2 === 0) { play('drone', 0, 'D2', 8.6, 0.75); play('drone', 0, n % 8 === 6 ? 'Ab2' : 'A2', 8.6, 0.5); play('drone', 2, 'D3', 5, 0.3); }
      line(play, 'cello', LOW, n, 0.6);
      if (n % 4 === 2) block(play, 'choir', [62, 63, 69], 0, 7, 0.45);
      if (n % 4 === 0) { play('deep', 0, 'd-deep', 1, 0.7); block(play, 'piano', [26 + 12, 50], 0, 6, 0.45); }
      if (n % 4 === 3) play('bell', 1.5, one(rnd, [81, 87, 74]), 3, 0.3);
      if (rnd() < 0.45) play('far', rnd() * 3, 'd-barrel', 1, 0.5);
      beat(play, 'war', 'd-taiko', 'X..x..x.X..x.xx.', 4, 0.7);
    },
  },

  /** Nine. */
  boss: {
    bpm: 148, beats: 4, room: [1.7, 0.9, 5000], gain: 1, bars: 40, from: 4,
    band: {
      grit: { play: 'grit', gain: -10, send: 0.08, drive: 3 }, brass: { play: 'brass', gain: -9, send: 0.3 }, stab: { play: 'brass', gain: -14, send: 0.3, pan: -0.2 }, choir: { play: 'choir', gain: -14.5, send: 0.5 }, bows: { play: 'bows', gain: -7, send: 0.25, pan: 0.25 },
      kick: kit(-8.5, { send: 0.06 }), sheet: kit(-8.5, { pan: 0.1, send: 0.25 }), war: kit(-7, { pan: -0.2 }), barrel: kit(-9, { pan: 0.35 }), rush: kit(1, { pan: 0.45 }), pipe: kit(0.5, { pan: -0.5, send: 0.35 }), crash: kit(-6.5, { send: 0.4 }),
      fury: hot(-4.5), high: { play: 'bows', gain: -7, hot: true, send: 0.3, pan: -0.3 }, over: { play: 'grit', gain: -14, hot: true, send: 0.15, drive: 2.5, pan: 0.2 }, alarm: { play: 'saw', gain: -13, hot: true, send: 0.5 }, bang: hot(0, { send: 0.3 }),
    },
    write(n, play, rnd) {
      const D = [38, 39, 41, 43, 44, 45, 48, 50], RIFF = ['0.00.00.1.0.2.1.', '0.00.00.4.3.2.1.'], CALL = sing('D4:3 Eb4 | F4:4 | Ab4:4 | - - G4:2 | F4:3 G4 | Ab4:4 | A4:4 | -'), MOVES = [8, 8, 10, 10, 0, 0, 1, 1];
      const k = n - 4, part = k < 0 ? -1 : k < 8 ? 0 : k < 16 ? 1 : k < 24 ? 2 : k < 32 ? 3 : 4, i = k < 0 ? n : k % 8, up = part === 2 ? MOVES[i] - (MOVES[i] > 6 ? 12 : 0) : 0, end = i % 4 === 3, quiet = part === 4 && i < 4;
      if (k < 0) { beat(play, 'war', 'd-taiko', n < 2 ? 'X.....x.X.......' : 'X..x..x.X.x.xxxx', 4, 0.8); beat(play, 'kick', 'd-kick', 'X.......X.......', 4, 0.8); if (!n) play('crash', 0, 'd-crash', 4, 0.9); if (n > 1) pick(play, 'grit', D, '0.......0.......', 4, 0.85, 1.6); if (n === 1 || n === 3) block(play, 'stab', [50, 56, 62], 2, 1.6, 0.8); return; }
      if (!quiet) { pick(play, 'grit', D.map(x => x + up), RIFF[i % 2], 4, 0.85, 0.24); beat(play, 'kick', 'd-kick', end ? 'X..x..x.X..x.xx.' : 'X..x..x.X..x..x.', 4, 0.8); beat(play, 'sheet', 'd-sheet', end ? '....X.......X.xx' : '....X.......X..o', 4, 0.8); beat(play, 'rush', 'd-shake', 'xoxxxoxxxoxxxoxx', 4, 0.65); }
      beat(play, 'war', 'd-taiko', quiet ? 'X..x..x.X..x.x.x' : 'x.....x...x.....', 4, quiet ? 0.85 : 0.65); if (end || quiet) beat(play, 'barrel', 'd-barrel', quiet ? '....X..x....X.x.' : '........x.xx.xXX', 4, 0.75);
      if (rnd() < 0.6) beat(play, 'pipe', 'd-pipe', '..x...x...x...x.', 4, 0.45);
      if (i === 0) play('crash', 0, 'd-crash', 4, 0.75);
      if (part === 1 || part === 3) line(play, 'brass', CALL, i, 0.8); if (part === 0 || quiet) { if (i % 2 === 0) block(play, 'stab', [50, 56, 62], 0, 0.5, 0.85); if (i % 4 === 1) block(play, 'stab', [51, 57, 63], 2.5, 0.9, 0.8); }
      if (part === 2) { block(play, 'choir', near({ bass: 0, tones: [(2 + MOVES[i]) % 12, (5 + MOVES[i]) % 12, (9 + MOVES[i]) % 12] }, 60), 0, 3.8, 0.7); pick(play, 'bows', [62, 65, 69, 74].map(x => x + up), '0121012101210121', 4, 0.6, 0.2); }
      beat(play, 'fury', 'd-kick', '..x...x...x...x.', 4, 0.6); beat(play, 'fury', 'd-tom', end ? 'x.xxx.xxx.xxxxxx' : 'x..x..x.x..x..x.', 4, 0.6); if (i % 4 === 0) play('bang', 0, 'd-crash', 4, 0.7); beat(play, 'bang', 'd-pipe', 'x...x...x...x...', 4, 0.6);
      pick(play, 'high', [74, 75, 77, 81, 80].map(x => x + (part === 2 ? up : 0)), i % 2 ? '0010201030204010' : '0010201000102010', 4, 0.72, 0.18); pick(play, 'over', D.map(x => x + 12 + up), RIFF[i % 2], 4, 0.7, 0.2);
      if (part === 1 || part === 3) line(play, 'alarm', CALL, i, 0.6, 24); else if (i % 2 === 0) line(play, 'alarm', sing('D6:2 Eb6:2'), 0, 0.5);
    },
  },

  /** Home. The same theme, but the light is on. */
  end: {
    bpm: 66, beats: 4, room: [3.4, 1.1, 5000], gain: 1, bars: 36, from: 20,
    band: {
      guitar: { play: 'guitar', gain: -4.5, send: 0.22, body: true, pan: -0.25 }, piano: { play: 'piano', gain: -3.5, send: 0.35, pan: 0.15 }, cello: { play: 'cello', gain: -10, send: 0.45, pan: 0.2 }, reed: { play: 'reed', gain: -20, send: 0.35 }, strings: { play: 'strings', gain: -18.5, send: 0.5 },
      bass: { play: 'upright', gain: -5, send: 0.08 }, kalimba: { play: 'kalimba', gain: -7, send: 0.5, pan: 0.4 }, drum: kit(-8), shake: kit(1, { pan: 0.4 }), saw: { play: 'saw', gain: -11, send: 0.6, pan: -0.2 },
    },
    write(n, play, rnd) {
      const HOME = sing('D4:1.5 E4:.5 F#4:2 | A4:3 G4 | E4:1.5 F#4:.5 G4:2 | D4:2 C#4:2 | D4:1.5 E4:.5 F#4 A4 | D5:3 B4 | B4:1.5 A4:.5 G4:2 | A4:2 E4:2'), LAMPS = sing('D5:1.5 C#5:.5 B4:2 | C#5:1.5 B4:.5 A4:2 | A4:2 F#4:2 | B4:1.5 A4:.5 F#4:2 | B4:1.5 A4:.5 G4 D4 | A4:2 F#4:2 | G4 B4 A4 C#5 | D5:4');
      const c1 = chords('D A/C# G A5 D Bm7 G A'), c2 = chords('G A F#m Bm G D/F# A7 D');
      const k = n - 4, part = k < 0 ? -1 : Math.floor(k / 8), i = k < 0 ? n % 4 : k % 8, c = k < 0 ? chords('D D G A')[i] : (part % 2 ? c2 : c1)[i];
      pick(play, 'guitar', hand(c, 38), i ? one(rnd, ['03142413', '03140314', '0.341.35']) : '03142413', 4, 0.55);
      if (part === 0) line(play, 'piano', HOME, i, 0.6, 12); if (part === 1) line(play, 'cello', LAMPS, i, 0.6); if (part === 2) { line(play, 'piano', HOME, i, 0.62, 12); line(play, 'cello', HOME, i, 0.5); } if (part === 3) { line(play, 'piano', LAMPS, i, 0.6); line(play, 'saw', LAMPS, i, 0.5, 12); }
      if (part >= 0) { play('bass', 0, above(c.bass, 38), 1.9, 0.6); play('bass', 2.5, above(c.tones[2], 38), 1.3, 0.45); block(play, 'reed', near(c, 57), 0, 3.9, 0.4); }
      if (part > 0) block(play, 'strings', near(c, 62), 0, 3.9, 0.42);
      if (part > 1) { beat(play, 'shake', 'd-shake', 'o.x.o.x.o.x.o.x.', 4, 0.5); beat(play, 'drum', 'd-kick', 'x.....x.x.......', 4, 0.5); }
      if (i % 2) pick(play, 'kalimba', hand(c, 62), one(rnd, ['....4.5.', '..5...6.', '.....465']), 4, 0.4, 2);
    },
  },
} satisfies Record<string, Tune>;
export type TuneId = keyof typeof TUNES;
