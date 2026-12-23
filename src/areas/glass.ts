import type { Area } from './area';

/** How the lifts look: planters on chains from the glass roof. */
const planter = { look: 'gh-planter', rail: false as const, rope: ['gh-chain', 7] as [string, number] };

/** The botanical garden's hothouse: boiler cellar, lily pond, palm house, and a steam shaft up to the scrapyard. */
export const glass: Area = {
  id: 'glass', title: 'THE GLASSHOUSE', w: 76, rows: [0, 34],
  solids: [
    [0, 0, 32, 10], [11, 10, 21, 3],                                      // earth and brick over the cellar
    [0, 18, 8, 16], [11, 18, 7, 2], [20, 18, 12, 2], [11, 24, 21, 10], [11, 20, 3, 4], [26, 20, 6, 4], // cellar floor, with a crawl space under it
    [32, 30, 17, 4], [49, 22, 4, 12], [53, 26, 23, 8],                    // pond bed, terrace, palm house floor
    [32, 6, 41, 1], [53, 7, 1, 9], [72, 7, 1, 16], [73, 8, 1, 1],         // glass roof, partition, east wall with a gutter nobody can climb past
  ],
  water: [[8, 20, 3, 14], [32, 26, 17, 4]],
  platforms: [[18, 18, 2, 'bare'], [18, 20, 2, 'bare'], [18, 22, 2, 'bare'], [57, 24, 3, 'bare'], [66, 24, 3, 'bare'], [60, 22, 6, 'sham']],
  lifts: [
    { a: [34, 21], b: [34, 15], w: 2, speed: 80, phase: 0, ...planter }, { a: [38.5, 21], b: [38.5, 15], w: 2, speed: 80, phase: 0.33, ...planter }, { a: [43, 21], b: [43, 15], w: 2, speed: 80, phase: 0.66, ...planter },
  ],
  jets: [
    { box: [14.5, 13, 1, 5], on: 900, off: 2100, phase: 0, kind: 'steam', from: 'up' },
    { box: [21.5, 13, 1, 5], on: 900, off: 2100, phase: 0, kind: 'steam', from: 'up' }, { box: [25.5, 13, 1, 5], on: 900, off: 2100, phase: 0.5, kind: 'steam', from: 'up' },
    { box: [59, 22, 1, 4], on: 900, off: 2400, phase: 0, kind: 'steam', from: 'down', sham: true }, { box: [66, 22, 1, 4], on: 900, off: 2400, phase: 0.5, kind: 'steam', from: 'down', sham: true }, // the pot falls on their pipe
    { box: [73, 21.5, 3, 0.5], on: 700, off: 2300, phase: 0, kind: 'steam', from: 'left' }, { box: [73, 17.5, 3, 0.5], on: 700, off: 2300, phase: 0.5, kind: 'steam', from: 'left' },
  ],
  camps: [[3, 18], [49.7, 22]],
  spawns: [
    ['hound', 26, 18, 22.8, 28.4], ['crawler', 27.5, 18, 22.8, 31.8],
    ['scavenger', 17, 18, 15.7, 17.9], ['magpie', 40, 18, 33, 48],
    ['spitter', 29.4, 18, 28.8, 30.2], ['crawler', 22, 24, 20.2, 25.8],
  ],
  fights: [{ room: [55, 12, 16, 16], gates: [[53, 16, 1, 10], [72, 23, 1, 3]], boss: true, waves: [
    [['hound', 55.5, 26, 54.2, 71.8], ['hound', 70, 26, 54.2, 71.8], ['spitter', 61, 22, 60.4, 61.6]],
    [['scavenger', 58.5, 24, 57.2, 59.8], ['scavenger', 67.5, 24, 66.2, 68.8], ['magpie', 63, 26, 55, 71]],
    [['begonia', 63, 26, 54.2, 71.8]],
  ] }],
  crates: [[6, 18], [7, 18], [16, 24], [24, 24], [30.8, 18], [52.5, 22], [12.2, 18], [55, 26], [71, 26]],
  scrap: [
    [9.5, 16, 1], [15, 17, 1], [23.5, 18, 1], [35, 14.6, 1], [39.5, 14.6, 1], [44, 14.6, 1], [35, 19, 1], [39.5, 19, 1], [44, 19, 1], [65.2, 22, 1],
    [74.5, 24, 1], [74.5, 20, 1], [74.5, 16, 1], [22.5, 24, 25],
  ],
  omen: { at: [32, 10, 4, 14], floor: 19.5, behind: 3 },
  secrets: [[14, 20, 12, 4]],
  notes: [['boiler', 1.1, 18], ['pods', 22.6, 18]],
  calls: [['order', [1, 12, 5, 7]], ['late', [33, 10, 6, 14]]],
  look: {
    tiles: 'glass-tiles', sheets: ['glass-props'], pictures: ['glass-roof', 'glass-fig', 'glass-stair', 'glass-begonias'], reach: [0, -3], plants: 0.4,
    crates: ['gh-seedbox', 'gh-bigpot'],
    second: [[30, 0, 2, 13], [30, 18, 2, 12], [32, 30, 17, 4], [49, 22, 4, 12], [53, 26, 23, 8], [72, 7, 1, 16], [73, 8, 1, 1]],
    hidden: [[32, 6, 41, 1], [53, 7, 1, 9]],
    backdrops: [
      { image: 'glass-sky', x: 0.05, y: 0.2, top: 0 },
      { image: 'glass-city', x: 0.2, y: 0.3, top: 0 },
      { image: 'glass-wall', x: 0.55, top: 7, only: [32, 7, 41, 23] },
      { image: 'glass-bank', x: 0.8, top: 7, shift: 314, only: [32, 7, 21, 23] },
      { image: 'glass-jungle', x: 0.8, top: 7, shift: 615, only: [53, 7, 20, 19] },
      { image: 'glass-rays', x: 0.7, top: 7, only: [32, 7, 41, 19] },
      { image: 'glass-vault', x: 0.6, top: 10, only: [0, 10, 32, 14] },
      { image: 'glass-cellar', x: 1, top: 10, tint: 0xb4b8bc, only: [0, 10, 32, 14] },
      { image: 'glass-shaft', x: 1, top: 12, shift: 64, only: [73, 12, 3, 14] },
      { image: 'glass-mist', x: 0.85, top: 23.2, drift: 7, only: [32, 20, 44, 6] },
      { image: 'glass-mist', x: 1, top: 24, drift: -10, alpha: 0.5, front: true, only: [32, 20, 17, 6] },
      { image: 'glass-mist', x: 1, top: 24, drift: -10, alpha: 0.5, front: true, only: [53, 20, 19, 6] },
    ],
    props: [
      // Solids and platforms drawn by hand
      ['glass-roof', 52.5, 6, { hang: true, depth: 1.1 }], ['gh-canopy', 62.5, 7.4, { depth: 1.12 }], ['gh-partition', 53.5, 7, { hang: true, depth: 1.1 }],
      ['gh-hatch', 19, 18, { hang: true, depth: 1.2 }], ['gh-shelf', 19, 20, { hang: true, depth: 1.2 }], ['gh-shelf', 19, 22, { hang: true, depth: 1.2 }],
      ['gh-stand', 58.5, 24, { hang: true, depth: 1.2 }], ['gh-stand', 67.5, 24, { hang: true, depth: 1.2, flip: true }], ['gh-gallery', 63, 22, { hang: true, depth: 1.2, sham: true }],
      ['gh-column', 60.4, 26, { sham: true }], ['gh-column', 65.65, 26, { flip: true, sham: true }], ['glass-begonias', 63, 22, { sham: true }],
      // Palm house
      ['glass-fig', 62.5, 26, { depth: -1.78 }], ['glass-stair', 70.3, 26, { depth: -1.77 }],
      ['gh-bigleaf', 54.9, 26, { depth: 0.4 }], ['gh-can', 56.3, 26],
      // Pond
      ['gh-fountain', 41.75, 27], ['gh-lily0', 33.4, 26, { depth: 3.1 }], ['gh-lily2', 37, 26, { depth: 3.1 }], ['gh-lily1', 39.6, 26, { depth: 3.1 }], ['gh-lily0', 44.6, 26, { depth: 3.1, flip: true }], ['gh-lily2', 47, 26, { depth: 3.1, flip: true }],
      ['gh-lily1', 35, 26.15, { depth: 3.1 }], ['gh-lily0', 38.4, 26.2, { depth: 3.1, flip: true }], ['gh-lily2', 42.6, 26.15, { depth: 3.1 }], ['gh-lily1', 45.8, 26.2, { depth: 3.1, flip: true }],
      ['gh-reeds', 48, 26.3], ['gh-reeds', 33, 26.3, { flip: true }],
      ['gh-balustrade', 51, 22],
      // Cellar
      ['gh-lamp', 4, 10, { hang: true, depth: 1.5 }], ['gh-lamp', 12.9, 13, { hang: true, depth: 1.5 }], ['gh-lamp', 21.1, 13, { hang: true, depth: 1.5 }],
      ['gh-barrow', 13.2, 18], ['gh-pots', 27.1, 18],
      ['m-warm', 6.75, 15.75, { depth: 0.3 }], ['m-pods', 21.5, 16.25, { depth: 0.3 }], ['m-child', 15.75, 22.75, { depth: 0.3 }], ['m-nine', 74.5, 17, { depth: 0.3 }],
    ],
    lights: [['warm', 4, 11.1], ['warm', 12.9, 14.1], ['warm', 21.1, 14.1], ['cold', 9.5, 14, 1.2]],
  },
};
