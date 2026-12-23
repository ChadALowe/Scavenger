// Everything the game wants to be heard goes through here. The sounds themselves are made in sound/.
import { clamp } from './geom';
import type { ClipId } from './sound/clips';
import { Mixer } from './sound/mixer';
import { VIEW } from './view';

export const mixer = new Mixer();
/** Browsers stay silent until the player has pressed something. */
export const wake = () => mixer.wake();
addEventListener('keydown', wake);
addEventListener('mousedown', wake);
addEventListener('pointerup', wake); // fingers count when they leave the screen
addEventListener('touchend', wake);
document.addEventListener('visibilitychange', () => { if (document.visibilityState === 'visible') mixer.rouse(); else mixer.sleep(); });

// --- how loud ------------------------------------------------------------------------
export type Dial = 'music' | 'effects';
export const LOUDEST = 10;
const KEY = 'scavenger-sound', levels = { music: 7, effects: 7, on: true };
try {
  const kept = JSON.parse(localStorage.getItem(KEY) ?? '{}');
  for (const dial of ['music', 'effects'] as const) if (Number.isInteger(kept[dial])) levels[dial] = clamp(kept[dial], 0, LOUDEST);
  levels.on = kept.on !== false;
} catch { /* nothing kept, or nothing that can be read */ }
/** Ears are slow to notice: half as many bars is a quarter of the strength. 7 is how it was made. */
const apply = () => mixer.volume((levels.music / 7) ** 2, (levels.effects / 7) ** 2, levels.on);
apply();
function change(to: Partial<typeof levels>) {
  Object.assign(levels, to);
  apply();
  try { localStorage.setItem(KEY, JSON.stringify(levels)); } catch { /* it just forgets */ }
}
export const level = (dial: Dial) => levels[dial];
export const setLevel = (dial: Dial, n: number) => change({ [dial]: clamp(n, 0, LOUDEST), on: true });
export const isMuted = () => !levels.on;
export const toggleMute = () => change({ on: !levels.on });
/** A press on a gamepad is not enough for some browsers. */
export const isBlocked = () => mixer.blocked;

// --- effects -------------------------------------------------------------------------
/** Signals sound the same every time. Everything else is a little different, like in life. */
const SIGNALS = new Set<ClipId>(['tell', 'beep', 'ready', 'mended', 'close', 'won', 'magpie-tell']);
let ear = 0;
/** Where the player listens from: the middle of the picture. */
export const listen = (x: number) => { ear = x; };
/** On which side something at `x` is heard. */
export const side = (x: number) => clamp((x - ear) / VIEW.w * 1.3, -0.8, 0.8);

/** Play an effect. With an `x` it happens there, and the walls around it answer. Without one it belongs to the screen. */
export function sfx(id: ClipId, x?: number, gain = 1) {
  if (x === undefined) { mixer.play(id, { gain, dry: true }); return; }
  const beyond = Math.max(0, Math.abs(x - ear) - VIEW.w / 2); // px outside the picture
  mixer.play(id, { pan: side(x), gain: gain / (1 + (beyond / 150) ** 2), speed: SIGNALS.has(id) ? 1 : 0.95 + Math.random() * 0.1 });
}
/** One syllable of a voice on the radio, for the letter it is at. */
export function speak(letter: string) {
  const vowel = letter.toLowerCase().replace('y', 'i');
  if ('aeiou'.includes(vowel)) mixer.play(`say-${vowel}` as ClipId, { dry: true, speed: 0.9 + Math.random() * 0.22 });
}
