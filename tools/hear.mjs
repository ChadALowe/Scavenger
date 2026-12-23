#!/usr/bin/env node
// Writes sounds of the game to a WAV file, to listen to them while working on them. Needs nothing but Node.
//   node tools/hear.mjs metro metro.wav          a minute of a tune: calm at first, then with the drums of a fight
//   node tools/hear.mjs air:metro air.wav 30     30 seconds of the background noise of an area
//   node tools/hear.mjs shoot shoot.wav          an effect, in all its variations
//   node tools/hear.mjs                          the names of everything
import { writeFileSync } from 'node:fs';
import './ts.mjs';

const { CLIPS, makeClip, takes } = await import('../src/sound/clips.ts'), { TUNES } = await import('../src/sound/tunes.ts'), { PLACES, Air } = await import('../src/sound/air.ts'), { Band } = await import('../src/sound/band.ts');
const [name, file, length = 60] = process.argv.slice(2), RATE = 44100, STEP = RATE / 2;
if (!name || !file) {
  console.log(`Tunes: ${Object.keys(TUNES).join(' ')}\nBackground: ${Object.keys(PLACES).map(p => `air:${p}`).join(' ')}\nEffects: ${Object.keys(CLIPS).join(' ')}`);
  process.exit(name ? 2 : 0);
}
const left = [], right = [], add = (l, r) => { left.push(l); right.push(r); }, steps = Math.ceil(Number(length) * RATE / STEP);
if (TUNES[name]) {
  const band = new Band(TUNES[name], RATE, 1);
  for (let i = 0; i < steps; i++) {
    const [l, r, hotL, hotR] = band.next(STEP), fight = Math.min(1, Math.max(0, (i - steps / 2) / 4)); // the drums come in over two seconds
    add(l.map((x, k) => x + hotL[k] * fight), r.map((x, k) => x + hotR[k] * fight));
  }
} else if (PLACES[name.replace('air:', '')]) {
  const air = new Air(PLACES[name.replace('air:', '')], RATE, 1);
  for (let i = 0; i < steps; i++) add(...air.run(STEP));
} else if (CLIPS[name]) {
  for (let i = 0; i < takes(name); i++) { const clip = makeClip(name, i), pause = new Float32Array(RATE * 0.4); add(clip, clip); add(pause, pause); }
} else { console.error(`Nothing is called ${name}. Without a name, all of them are listed.`); process.exit(2); }

const n = left.reduce((sum, part) => sum + part.length, 0), wav = Buffer.alloc(44 + n * 4);
wav.write('RIFF', 0); wav.writeUInt32LE(36 + n * 4, 4); wav.write('WAVEfmt ', 8); wav.writeUInt32LE(16, 16); wav.writeUInt16LE(1, 20); wav.writeUInt16LE(2, 22);
wav.writeUInt32LE(RATE, 24); wav.writeUInt32LE(RATE * 4, 28); wav.writeUInt16LE(4, 32); wav.writeUInt16LE(16, 34); wav.write('data', 36); wav.writeUInt32LE(n * 4, 40);
let at = 44;
const put = x => { wav.writeInt16LE(Math.round(Math.min(1, Math.max(-1, x)) * 32767), at); at += 2; };
left.forEach((l, i) => { for (let k = 0; k < l.length; k++) { put(l[k]); put(right[i][k]); } });
writeFileSync(file, wav);
console.log(`${file}: ${(n / RATE).toFixed(1)} s`);
