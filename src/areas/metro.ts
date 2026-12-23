import type { Area, Prop } from './area';

/** Tutorial. A flooded station, then a shaft up to the street. */
export const metro: Area = {
  id: 'metro', title: 'LINE 4', w: 55, rows: [0, 28],
  solids: [
    [0, 14, 50, 3], [0, 24, 14, 4], [17, 24, 12, 4], [21, 22, 3, 2],
    [32, 24, 23, 4], [37, 22, 5, 2],
    [50, 14, 2, 7], // shaft
    [30, 0, 20, 10], [30, 10, 12, 4], [50, 0, 2, 11], [52, 4, 1, 1], // the building over it, with a forgotten ticket office
  ],
  cracked: [[50, 11, 2, 3]],
  platforms: [[52, 14, 3]],
  water: [[14, 26, 3, 2], [29, 26, 3, 2]],
  camps: [[3, 24], [46, 24]],
  spawns: [
    ['hound', 26, 24, 24.2, 28.8],
    ['scavenger', 40, 22, 37.2, 41.8],
    ['crawler', 45.5, 14, 42.2, 49.8], // in the ticket office
  ],
  crates: [[19, 24], [33, 24], [34, 24], [35, 24], [43.5, 14], [45, 14]],
  scrap: [
    [8, 24, 1], [9, 24, 1], [10, 24, 1], [14.6, 22.6, 1], [15.5, 22, 1], [16.4, 22.6, 1], [22, 22, 1], [23, 22, 1], [29.6, 22.6, 1], [30.5, 22, 1], [31.4, 22.6, 1],
    [53.5, 20.5, 1], [53.5, 18, 1], [53.5, 15.5, 1], [48.4, 14, 25],
  ],
  secrets: [[42, 10, 8, 4]],
  gear: [['hammer', 46.6, 14]],
  notes: [['rota', 11.6, 24], ['hammer', 42.9, 12.6, 'wall']],
  calls: [['hello', [44, 18, 6, 6]]],
  hints: [
    [5, 20.4, 'Move: A D or arrows\nJump: Space (hold = higher)', 'Move: Stick\nJump: A (hold = higher)', 'Move: slide your left thumb\nJump: hold = higher'],
    [13, 20.4, 'Jump the water'],
    [23, 19.4, 'Attack: J or X (press 3 times)\nDodge: L or Shift', 'Attack: X (press 3 times)\nDodge: B', 'Attack: tap 3 times, or hold\nDodge: slip right past them'],
    [34, 19.6, 'Shoot: K or C\nBlade hits reload the gun\nSwing at bullets to return them', 'Shoot: Y\nBlade hits reload the gun\nSwing at bullets to return them', 'Shoot from far away\nBlade hits reload the gun\nSwing at bullets to return them'],
    [44, 18.8, 'Camps save the game.\nBuild upgrades from your scrap here'],
    [50.6, 21.5, 'Jump off\nthe walls'],
  ],
  look: {
    tiles: 'metro-tiles', sheets: ['metro-props'], window: [17, 24],
    backdrops: [
      { image: 'metro-far', x: 0.35, top: 17, tint: 0xaab2b8 },
      { image: 'metro-wall', x: 0.6, top: 17, tint: 0xaab2b8 },
      { image: 'metro-columns', x: 0.8, top: 17, tint: 0xaab2b8 },
      { image: 'metro-wall', x: 1, top: 10, shift: 76, tint: 0x747d84, only: [52, 14, 3, 3] }, // back of the shaft
      { image: 'metro-far', x: 0.7, top: 8.4, tint: 0x6d757b, only: [42, 10, 8, 4] },           // a tunnel behind the arch
      { image: 'metro-wall', x: 0.9, top: 8.4, tint: 0x8c959c, only: [42, 10, 8, 4] },
    ],
    plants: 0.62, standing: [[21, 22, 3, 2], [37, 22, 5, 2]],
    props: [
      ...[8, 25.5, 35, 46].map((x): Prop => ['lamp', x, 17, { hang: true, depth: 1.5 }]),
      ['bench', 10.6, 24], ['bench', 43.6, 24],
      ['m-beds', 39.5, 23.75, { depth: 1.16 }], ['m-days', 32.75, 26.625, { depth: 1.16 }], ['m-knock', 49.75, 16.25, { depth: 1.16 }],
    ],
    lights: [['warm', 8, 18.44], ['warm', 25.5, 18.44], ['warm', 35, 18.44], ['warm', 46, 18.44], ['cold', 15.5, 17, 2], ['cold', 30.5, 17, 2]],
  },
};
