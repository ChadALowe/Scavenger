// The weapons that lie hidden in secret rooms: their numbers, and what the card says when one is found. How they work is in player.ts and scene.ts.
import type { Swing } from './tuning';

export type Gear = 'hammer' | 'shotgun' | 'bombs';

/** The hammer's two blows. `heavy` ones break shields and armour, and one is enough for anybody without either. Three frames of wind-up in the art instead of two. */
export const HAMMER: Swing[] = [
  { windup: 170, active: 90, recover: 220, damage: 6, reach: 66, height: 54, lunge: 120, knock: 300, stop: 110, heavy: true },
  { windup: 220, active: 90, recover: 320, damage: 10, reach: 66, height: 96, lunge: 80, knock: 240, stop: 150, heavy: true },
];
/** The shotgun, per barrel. It fires both when there are shells for both. */
export const SCATTER = { pellets: 4, spread: 0.2, speed: 740, life: 250, damage: 1, knock: 190, cooldown: 620, kick: 95 };
/** Firebombs: how many fit in the coat, the throw, and the blow when one bursts. The fire itself is in hazards.ts. */
export const BOMBS = { most: 3, vx: 290, vy: -250, g: 880, damage: 4, reach: 42 };

export const GEAR: Record<Gear, { name: string; text: string; how: [keys: string, pad: string, touch: string] }> = {
  hammer: {
    name: 'Pipe hammer', text: 'Slow, but one blow breaks shields,\narmour and cracked walls.',
    how: ['Q: change weapons', 'Left bumper: change weapons', 'The small button beside Attack changes weapons'],
  },
  shotgun: {
    name: 'Shotgun', text: 'Two barrels, two shells a shot.\nTerrible up close, useless from afar.',
    how: ['Q: change weapons', 'Left bumper: change weapons', 'The small button beside Attack changes weapons'],
  },
  bombs: {
    name: 'Firebombs', text: 'Whoever stands in the fire burns, and so do spores.\nEvery camp has new ones for you.',
    how: ['G: throw one', 'Left trigger: throw one', 'The small button beside Shoot throws one'],
  },
};
