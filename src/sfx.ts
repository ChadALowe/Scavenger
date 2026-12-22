// Placeholder sounds, synthesised so there are no audio files yet.
let ctx: AudioContext | undefined;
let muted = false;
/** Browsers stay silent until the player has pressed something. */
export const wake = () => { ctx ??= new AudioContext(); void ctx.resume(); };
addEventListener('keydown', wake);
addEventListener('mousedown', wake);
addEventListener('pointerup', wake); // fingers count when they leave the screen
addEventListener('touchend', wake);
export const toggleMute = () => (muted = !muted);
export const isMuted = () => muted;
/** A press on a gamepad is not enough for some browsers. */
export const isBlocked = () => ctx?.state === 'suspended';

function tone(type: OscillatorType, from: number, to: number, ms: number, vol: number) {
  if (!ctx || muted || ctx.state !== 'running') return;
  const t = ctx.currentTime, end = t + ms / 1000;
  const o = ctx.createOscillator(), g = ctx.createGain();
  o.type = type;
  o.frequency.setValueAtTime(from, t);
  o.frequency.exponentialRampToValueAtTime(to, end);
  g.gain.setValueAtTime(vol, t);
  g.gain.exponentialRampToValueAtTime(0.001, end);
  o.connect(g).connect(ctx.destination);
  o.start(t); o.stop(end);
}
export const sfx = {
  jump: () => tone('square', 190, 360, 90, 0.04),
  dodge: () => tone('triangle', 420, 120, 160, 0.09),
  swing: () => tone('triangle', 520, 170, 80, 0.07),
  hit: () => { tone('square', 170, 50, 110, 0.1); tone('sawtooth', 900, 200, 45, 0.05); },
  clank: () => tone('square', 1250, 850, 90, 0.05),
  shoot: () => tone('sawtooth', 640, 90, 120, 0.07),
  empty: () => tone('square', 120, 100, 50, 0.05),
  hurt: () => tone('sawtooth', 230, 60, 260, 0.11),
  tell: () => tone('square', 620, 720, 90, 0.035),
  boom: () => { tone('sawtooth', 95, 28, 380, 0.16); tone('square', 60, 30, 300, 0.1); },
  drop: () => tone('triangle', 900, 260, 300, 0.05),
  thud: () => { tone('sawtooth', 62, 26, 300, 0.09); },
  mend: () => tone('triangle', 240, 420, 420, 0.06),
  ready: () => { tone('square', 740, 1110, 90, 0.03); },
  breach: () => { tone('sawtooth', 320, 40, 260, 0.13); tone('square', 900, 120, 120, 0.06); },
  close: () => tone('triangle', 900, 1500, 110, 0.05),
  beep: () => tone('square', 1150, 1150, 40, 0.03),
  splash: () => tone('triangle', 260, 90, 160, 0.07),
  camp: () => { tone('triangle', 330, 660, 300, 0.09); },
  scrap: () => tone('triangle', 880 + Math.random() * 260, 1500, 60, 0.045),
  crate: () => { tone('square', 210, 70, 90, 0.08); tone('sawtooth', 480, 120, 70, 0.05); },
  pick: () => tone('square', 520, 560, 30, 0.03),
  buy: () => { tone('triangle', 300, 900, 260, 0.1); tone('square', 600, 1200, 180, 0.03); },
  no: () => tone('square', 170, 120, 120, 0.05),
};
