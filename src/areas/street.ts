import type { Area, Backdrop } from './area';

/** Above ground: ruined blocks, craters and the first armoured enemy. */
export const street: Area = {
  id: 'street', title: 'THE STREET', w: 60, rows: [0, 28],
  solids: [
    [0, 14, 20, 14], [15, 13, 2, 1], // the block at 15 is a car
    [23, 14, 14, 14], [27, 12, 3, 2], [31, 10, 5, 4],
    [40, 14, 9, 1], [51, 14, 6, 1], [40, 15, 9, 13], [54, 15, 3, 13], [49, 17, 5, 11], [49, 16, 1, 1], // a drain under the road
  ],
  platforms: [[49, 14, 2], [23.9, 11.75, 2.6, 'bare'], [50.9, 11.75, 2.6, 'bare']], // its grate, and the roofs of the bus shelters
  water: [[20, 17, 3, 11], [37, 17, 3, 11], [57, 17, 3, 11]],
  spawns: [
    ['brute', 11, 14, 3, 14.8],
    ['hound', 25, 14, 23.2, 26.8],
    ['scavenger', 34, 10, 31.2, 35.8],
    ['hound', 46, 14, 40.5, 56.8],
    ['hound', 50, 14, 40.5, 56.8],
    ['scavenger', 55, 14, 49, 56.8],
  ],
  crates: [[6.5, 14], [7.6, 14], [28.5, 12], [43.6, 14], [54.6, 14]],
  scrap: [[16, 13, 1], [21, 12.4, 1], [22, 12.4, 1], [33, 10, 1], [38, 12, 1], [39, 12.4, 1], [58, 12.4, 1], [59, 12.4, 1], [52, 17, 5], [53.2, 17, 5]],
  secrets: [[50, 15, 4, 2]],
  hints: [[5, 9.6, 'Armoured: hit it from behind\nor just after it slams']],
  look: {
    tiles: 'street-tiles', sheets: ['street-props'],
    window: [0, 14], reach: [3, 0], above: 0x292c40, // the open top of the metro shaft
    hidden: [[15, 13, 2, 1]], standing: [[15, 13, 2, 1], [27, 12, 3, 2], [31, 10, 5, 4]],
    second: [[27, 12, 3, 2], [31, 10, 5, 4]],
    backdrops: [
      { image: 'street-sky', x: 0.05, top: 0, shift: 88 },
      { image: 'street-skyline', x: 0.2, top: 0, shift: 352 },
      { image: 'street-blocks', x: 0.45, top: 0, shift: 912 },
      { image: 'street-viaduct', x: 0.7, top: 0, shift: 282 },
      { image: 'metro-wall', x: 0.9, top: 13, tint: 0x747d84, only: [49, 15, 5, 2] },
      ...[[20, 76], [37, 44], [57, -84]].map(([x, shift]): Backdrop => ({ image: 'metro-wall', x: 1, top: 10, shift, tint: 0x747d84, only: [x, 14, 3, 3] })), // brick behind the pits
      { image: 'street-mist', x: 0.8, top: 11, drift: 8 },
      { image: 'street-mist', x: 1, top: 12.19, drift: 12, alpha: 0.55, front: true },
    ],
    props: [
      ['car', 16, 14, { depth: 1.1 }],
      ['sign', 2.2, 14], ['streetlamp', 7, 14], ['tyres', 18.4, 14], ['traffic', 19.2, 14, { flip: true }],
      ['shelter', 25.2, 14], ['streetlamp', 42.5, 14, { flip: true }], ['tyres', 44.6, 14], ['sign', 48, 14],
      ['shelter', 52.2, 14], ['traffic', 56, 14],
    ],
  },
};
