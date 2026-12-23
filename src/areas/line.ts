import type { Area, Backdrop, Prop } from './area';

/** The view from the railway. Repeated for the strip above the glasshouse, which can be seen from the end of the line. */
const view = (only?: Backdrop['only']): Backdrop[] => [
  { image: 'line-sky', x: 0.03, y: 0.05, top: -22, only },
  { image: 'line-clouds', x: 0.06, y: 0.08, top: -23, drift: 2.5, only },
  { image: 'line-far', x: 0.12, y: 0.12, top: -16.4, only },
  { image: 'line-mist', x: 0.2, y: 0.22, top: -14.6, drift: 5, only },
  { image: 'line-city', x: 0.28, y: 0.34, top: -18.2, only },
  { image: 'line-mist', x: 0.4, y: 0.42, top: -10.6, shift: 300, drift: 9, only },
  { image: 'line-viaduct', x: 0.5, y: 0.58, top: -16, only },
  { image: 'line-mist', x: 0.7, y: 0.75, top: 2, shift: 120, drift: 14, alpha: 0.7, only },
];

/** An elevated railway high over the city: trolleys, a stranded train, live wires, and a carriage hanging off the end. */
export const line: Area = {
  id: 'line', title: 'THE HIGH LINE', w: 131, rows: [-32, 24],
  solids: [
    [0, -23, 4, 1], [7, -32, 9, 10], [6, -32, 11, 1], [2, -22, 1, 8], [2, -14, 14, 38], [0, 4, 2, 20], // canopy, clock tower with a crown nobody can climb over, station wall, station pier
    [16, -14, 10, 2], [16, -12, 3, 2], [16, -10, 10, 34],                 // first deck with a niche in its pier
    [34, -14, 20, 2], [34, -12, 2, 36], [52, -12, 2, 36],                 // carriage deck and its piers
    [37, -18, 3, 1], [42, -18, 4, 1], [48, -18, 3, 1],                    // carriage roof
    [68, -14, 26, 2], [68, -12, 2, 36], [92, -12, 2, 36],                 // junction
    [113, -14, 7, 2], [113, -12, 2, 36],
    [26, -5, 8, 2], [54, -5, 14, 2], [94, -5, 19, 2],                     // fallen lower girders that carry the rebar
    [119, -12, 1, 30], [124, -17, 1, 12], [124, -2, 1, 16],               // hanging carriage, then the way down
    [125, -2, 4, 4], [129, -23, 2, 25], [121, -24, 10, 1],                // pier head outside the carriage, signal bridge overhead
    [119, 18, 12, 6], [125, 2, 6, 12],
  ],
  cracked: [[124, -5, 1, 3]],
  platforms: [
    [19.6, -16.4, 3.2, 'bare'], [28, -12, 2, 'bare'], // the first is the top of the lockers
    [35, -16, 2, 'bare'], [40, -18, 2, 'bare'], [46, -18, 2, 'bare'], [40, -16, 2, 'bare'], [46, -16, 2, 'bare'],
    [76, -16, 3], [88, -16, 3], [81, -18, 5], [102, -16, 3, 'bare'],
    [120, -11, 2, 'bare'], [122, -8, 2, 'bare'], [120, -5, 2, 'bare'], [122, -2, 2, 'bare'], [120, 1, 2, 'bare'],
    [122, 5, 2, 'bare'], [120, 8, 2, 'bare'], [122, 11, 2, 'bare'], [120, 15, 2, 'bare'],
  ],
  crumbles: [[56, -14, 2, 'l-ties'], [60, -14, 2, 'l-ties'], [64, -14, 2, 'l-ties']],
  lifts: [{ a: [26.5, -14], b: [30.5, -14], w: 3, speed: 80, look: 'l-trolley3', rail: false }, { a: [94.5, -14], b: [108.5, -14], w: 4, speed: 112, pause: 1000, look: 'l-trolley4', rail: false }],
  jets: [
    { box: [38, -21.6, 1, 3.6], on: 700, off: 2100, phase: 0, kind: 'arc', from: 'up' },
    { box: [44, -21.6, 1, 3.6], on: 700, off: 2100, phase: 0.5, kind: 'arc', from: 'up' },
  ],
  spikes: [[0, 2, 2, 2], [26, -7, 8, 2], [54, -7, 14, 2], [94, -7, 19, 2]],
  camps: [[5, -14], [70, -14]],
  spawns: [
    ['magpie', 21, -14, 17, 25.5],
    ['hound', 44, -14, 37.2, 50.8], ['warden', 48, -14, 37.2, 50.8], ['scavenger', 49.5, -18, 48.2, 50.8], ['magpie', 45, -18, 38, 53],
    ['magpie', 62, -14, 55, 68],
    ['scavenger', 103.5, -16, 102.2, 104.8], ['magpie', 107, -14, 96, 112],
    ['scavenger', 123, -2, 122.1, 123.9], ['scavenger', 121, 8, 120.1, 121.9],
  ],
  fights: [{ room: [75, -25, 18, 15], gates: [[73, -26, 1, 12], [93, -26, 1, 12], [73, -27, 21, 1]], waves: [
    [['magpie', 80, -14, 74.5, 83], ['magpie', 87, -14, 84, 92.5]],
    [['brute', 87, -14, 74.2, 92.8], ['magpie', 80, -14, 74.5, 92.5]],
    [['hound', 80, -14, 74.2, 92.8], ['hound', 92, -14, 74.2, 92.8], ['scavenger', 83.5, -18, 81.2, 85.8], ['magpie', 87, -14, 74.5, 92.5]],
  ] }],
  crates: [[12, -14], [13, -14], [22, -10], [24, -10], [49.6, -14], [52.8, -14], [85, -18], [115, -14], [116, -14], [127.6, -2]],
  scrap: [
    [19, -14, 1], [21, -14, 1], [23, -14, 1], [28, -16, 1], [30, -16.6, 1], [32, -16, 1], [41, -19, 1], [47, -19, 1], [57, -15.6, 1], [61, -15.6, 1], [65, -15.6, 1],
    [98, -16, 1], [103.5, -16, 1], [109, -16, 1], [121, -11, 1], [123, -8, 1], [121, -5, 1], [123, 5, 1], [121, 8, 1], [123, 11, 1],
    [50.4, -18, 5], [25, -10, 25], [126.4, -2, 25],
  ],
  secrets: [[19, -12, 7, 2], [125, -5, 4, 3]],
  gear: [['bombs', 20.4, -10]],
  notes: [['train', 38.4, -14], ['desk', 73.5, -14]],
  calls: [['line', [3, -20, 6, 7]], ['desk', [68, -20, 5, 7]]],
  hints: [[11.5, -18.2, 'Magpies drop charges.\nHit one while it glows,\nor knock its charge away']],
  look: {
    tiles: 'line-tiles', sheets: ['line-props', 'line-train', 'line-junction', 'line-under', 'line-walls', 'line-wreck'],
    pictures: ['line-tower', 'line-legs', 'line-canopy', 'line-pier', 'line-hang'],
    level: -21,
    // Station masonry. Everything else is railway steel.
    second: [
      [0, -23, 4, 1], [2, -22, 1, 8], [2, -14, 14, 38], [0, 4, 2, 20], [16, -14, 10, 2], [16, -12, 3, 2], [16, -10, 10, 34],
      [125, -2, 4, 4], [129, -23, 2, 25], [119, 18, 12, 6], [125, 2, 6, 12],
    ],
    hidden: [
      [7, -32, 9, 10], [6, -32, 11, 1], [37, -18, 3, 1], [42, -18, 4, 1], [48, -18, 3, 1],                                // clock tower, carriage roof
      [34, -12, 2, 36], [52, -12, 2, 36], [68, -12, 2, 36], [92, -12, 2, 36], [113, -12, 2, 36],         // piers
      [26, -5, 8, 2], [54, -5, 14, 2], [94, -5, 19, 2],                                                  // fallen girders
      [119, -12, 1, 30], [124, -17, 1, 12], [124, -2, 1, 16],                                            // hanging carriage
    ],
    backdrops: [...view(), ...view([131, -32, 14, 32])], above: 0x454d63,
    plants: 0.45,
    props: [
      // station
      ['line-tower', 11.5, -32, { hang: true, depth: 1.1 }], ['line-legs', 11.5, -14], ['line-canopy', 21.5, -14],
      ['l-planter', 3.8, -14], ['l-bench', 10, -14], ['l-board', 16.9, -14], ['l-lockers', 21.2, -14], ['l-bench', 24.6, -14, { flip: true }], ['l-ticket', 19, -14],
      ['l-store', 22.5, -10],
      ['l-beam256', 30, -13.125, { hang: true }], ['l-stump', 29, -12, { hang: true, depth: 1.2 }], ['l-wreck256', 30, -5.75, { hang: true, depth: 1.1 }],
      // carriage 417
      ['l-mast', 35.69, -14, { depth: 0.45 }], ['l-mast', 52.31, -14, { flip: true, depth: 0.45 }], ['l-wires', 44, -23.44, { hang: true, depth: 0.46 }],
      ['l-train', 44, -18, { hang: true }], ['l-roof', 44, -18.21875, { hang: true, depth: 1.1 }], ['l-skirt', 44, -14, { hang: true, depth: 1.21 }],
      ['l-cases', 36, -16, { hang: true, depth: 1.2 }], ['l-shelf', 41, -16, { hang: true, depth: 1.2 }], ['l-shelf', 47, -16, { hang: true, depth: 1.2, flip: true }],
      ['l-truss512', 44, -12, { hang: true }],
      ['l-rails', 61, -13.9, { hang: true }], ['l-wreck448', 61, -5.75, { hang: true, depth: 1.1 }],
      // junction
      ['l-box', 71.4, -14], ['l-bridge', 84, -14], ['l-levers', 83.6, -14], ['l-buffer', 91.7, -14], ['l-cabinet', 86.9, -14], ['l-point', 79.9, -14],
      ['l-truss704', 81, -12, { hang: true }],
      ['l-beam608', 103.5, -13.125, { hang: true }], ['l-semaphore', 104.5, -16], ['l-perch', 103.5, -16, { hang: true, depth: 1.2 }], ['l-wreck608', 103.5, -5.75, { hang: true, depth: 1.1 }],
      // the end of the line
      ['l-mast', 115, -14], ['l-buffer', 118.2, -14, { flip: true }],
      ...[35, 53, 69, 93, 114].map((x): Prop => ['line-pier', x, -12, { hang: true, depth: 1.1 }]),
      ['line-hang', 122, -17, { hang: true }], ['l-bent', 120.6, -14.1, { hang: true, depth: 0.9 }], ['l-wheels', 125.87, -16, { hang: true }],
      ['l-wall-roof', 119.5, -12, { hang: true, depth: 1.1 }], ['l-wall-floor1', 124.5, -17, { hang: true, depth: 1.1 }], ['l-wall-floor2', 124.5, -2, { hang: true, depth: 1.1 }],
      ...[-11, -5, 1, 8, 15].map((y): Prop => ['l-rack', 121, y, { hang: true, depth: 1.2 }]),
      ...[-8, -2, 5, 11].map((y): Prop => ['l-seat', 123, y, { hang: true, depth: 1.2 }]),
      ['l-hammock', 127, -2], ['l-passage', 125, 18],
      ['m-gap', 20.75, -12.625, { depth: 1.16 }], ['m-below', 24.75, -12.125, { depth: 1.16 }], ['m-hello', 129.875, -3.5, { depth: 1.21 }],
    ],
  },
};
