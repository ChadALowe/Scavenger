// Every number that affects game feel lives here. Distances are px, times are ms.
export const T = {
  runSpeed: 190, groundAccel: 1700, airAccel: 1250, groundStop: 2100,
  gravity: 1100, fallMultiplier: 1.4, maxFall: 620,
  jumpSpeed: 430, jumpCut: 0.45, coyote: 90, jumpBuffer: 120,
  wallSlide: 75, wallJumpX: 230, wallJumpY: 400, wallLock: 140,
  dodgeSpeed: 380, dodgeTime: 270, dodgeInvuln: 250, dodgeCooldown: 330,
  hitstop: 1, // multiplier on every freeze-frame
  shake: 1,   // multiplier on every screen shake
  shotSpeed: 560, shotDamage: 2, shotCooldown: 210,
  maxHp: 6, maxAmmo: 6, hurtInvuln: 900,
};
export type TuningKey = keyof typeof T;

export interface Swing {
  windup: number; active: number; recover: number;
  damage: number; reach: number; height: number; lunge: number; knock: number; stop: number;
  heavy?: boolean;
}
export const COMBO: Swing[] = [
  { windup: 60, active: 80, recover: 170, damage: 2, reach: 50, height: 40, lunge: 130, knock: 90, stop: 55 },
  { windup: 60, active: 80, recover: 180, damage: 2, reach: 54, height: 44, lunge: 150, knock: 100, stop: 60 },
  { windup: 130, active: 100, recover: 290, damage: 4, reach: 66, height: 60, lunge: 230, knock: 260, stop: 110 },
];

const SLIDERS: [TuningKey, string, number, number, number][] = [
  ['runSpeed', 'Run speed', 100, 320, 5], ['groundAccel', 'Ground acceleration', 400, 4000, 50],
  ['gravity', 'Gravity', 600, 2000, 25], ['fallMultiplier', 'Fall multiplier', 1, 2.5, 0.05],
  ['jumpSpeed', 'Jump strength', 300, 650, 5], ['wallJumpX', 'Wall jump push', 120, 360, 5],
  ['dodgeSpeed', 'Dodge speed', 200, 600, 10], ['dodgeTime', 'Dodge length', 120, 500, 10],
  ['dodgeInvuln', 'Dodge invulnerability', 0, 500, 10],
  ['hitstop', 'Hit freeze', 0, 2.5, 0.1], ['shake', 'Screen shake', 0, 2.5, 0.1],
];
const defaults = { ...T };

export function toggleTuningPanel() {
  const el = document.getElementById('tuning')!;
  el.hidden = !el.hidden;
  if (el.hidden) return;
  el.innerHTML = '<b>Live tuning</b> (T to close)';
  for (const [key, name, min, max, step] of SLIDERS) {
    const row = document.createElement('label');
    const out = document.createElement('output');
    const input = document.createElement('input');
    Object.assign(input, { type: 'range', min, max, step });
    input.value = String(T[key]);
    out.textContent = input.value;
    input.oninput = () => { T[key] = Number(input.value); out.textContent = input.value; };
    input.onchange = () => input.blur(); // hand the keyboard back to the game
    row.append(name, out, input);
    el.append(row);
  }
  const button = (text: string, fn: (b: HTMLButtonElement) => void) => {
    const b = document.createElement('button');
    b.textContent = text;
    b.onclick = () => { b.blur(); fn(b); };
    el.append(b);
  };
  button('Reset', () => { Object.assign(T, defaults); el.hidden = true; toggleTuningPanel(); });
  button('Copy values', b => {
    navigator.clipboard.writeText(JSON.stringify(T, null, 2)).then(
      () => { b.textContent = 'Copied'; }, () => { b.textContent = 'Copy failed'; });
  });
}
