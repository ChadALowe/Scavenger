import type { Area } from './area';

/** The last camp and the boss. */
export const scrapyard: Area = {
  id: 'scrapyard', title: 'THE SCRAPYARD', w: 30, rows: [0, 34],
  solids: [[0, 14, 30, 20], [28, 0, 2, 14]],
  camps: [[3, 14]],
  crates: [[1.1, 14], [6, 14]],
  notes: [['yard', 6.9, 14]],
  calls: [['yard', [0, 6, 6, 9]]],
  look: {
    tiles: 'street-tiles', sheets: ['street-props'], pictures: ['street-yard', 'street-gate'], window: [0, 14], reach: [3, 0], // the open top of the steam shaft
    backdrops: [
      { image: 'street-sky', x: 0.05, top: 0, shift: 184 },
      { image: 'street-skyline', x: 0.2, top: 0, shift: 736 },
      { image: 'street-blocks', x: 0.45, top: 0, shift: 816 },
      { image: 'street-viaduct', x: 0.7, top: 0, shift: 346 },
      { image: 'street-mist', x: 0.8, top: 11, drift: 8 },
      { image: 'street-mist', x: 1, top: 12.19, drift: 12, alpha: 0.55, front: true },
    ],
    props: [
      ['street-yard', 18, 14, { depth: -1.6 }], ['street-gate', 7.3125, 14, { depth: 0.4 }],
      ['sign', 1.3, 14], ['tyres', 5.6, 14],
      ['m-lost', 4, 15.625, { depth: 1.16 }], ['m-sign', 25.5, 15.75, { depth: 1.16 }],
    ],
  },
};

/** The fight, in this area's own tiles. */
export const BOSS = { left: 8, right: 28, floor: 14, start: 23, door: [7, 0, 1, 14], /** Just above the view, so nobody climbs out. */ lid: [7, 3, 22, 1] } as const;
