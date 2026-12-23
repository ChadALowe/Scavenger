import type { Area, Backdrop, Prop } from './area';

/** The back wall of a room: one picture that stands still, its top left corner on this tile. */
const room = (image: string, x: number, y: number, w: number, h: number): Backdrop => ({ image, x: 1, top: y, shift: -x * 32, only: [x, y, w, h] });
/** The city outside. Repeated for the strip over the street, which the camera sees from the roof. */
const city = (only?: Backdrop['only']): Backdrop[] => [
  { image: 'street-sky', x: 0.05, y: 0.06, top: -39, shift: 184, only },
  { image: 'hotel-city', x: 0.12, y: 0.1, top: -33.7, only },
  { image: 'hotel-roofs', x: 0.3, y: 0.18, top: -28.5, only },
];

/**
 * In through the lobby, back along a rotten corridor, up through the ballroom, then out of the lift shaft's broken
 * window and up the letters of the sign.
 */
export const hotel: Area = {
  id: 'hotel', title: 'HOTEL MERIDIAN', w: 50, rows: [-34, 22],
  solids: [
    [0, 14, 10, 8], [12, 14, 8, 2], [10, 20, 10, 2], [20, 14, 30, 8],     // forecourt, lobby floor, cellar
    [6, -20, 2, 31], [3, 9, 3, 1],                                        // west front with a porch roof; the door is rows 11-13
    [8, 6, 15, 1], [27, 6, 3, 1], [33, 6, 7, 8],                          // first floor, east block
    [33, 2, 1, 1], [11, 0, 29, 2],                                        // above the linen closet, ballroom floor
    [11, -8, 1, 5], [31, -8, 1, 5],                                       // ballroom side walls over its doors
    [8, -10, 26, 2], [34, -10, 1, 7], [34, -18, 1, 5],                    // ballroom ceiling, lift shaft wall with the attic opening
    [8, -18, 17, 8], [25, -18, 9, 4],                                     // attic
    [38, -6, 1, 12], [38, -12, 1, 3], [38, -18, 1, 3],                    // east wall with two broken windows
    [6, -20, 33, 2], [21, -24, 4, 4], [13, -26, 5, 4],                    // roof, stair hut, water tank
    [40, 4, 10, 10],                                                      // rubble in the alley
  ],
  cracked: [[33, 3, 1, 3]],
  platforms: [
    [10, 14, 2], [10, 16, 2], [10, 18, 2],                                // cellar trapdoor and rungs
    [15, 12, 3, 'bare'], [19, 10, 14], [30, 12, 3], [30, 8, 3], [30, 6, 3],       // luggage cart, gallery, stairs
    [8, 4, 3], [8, 2, 3], [8, 0, 3],                                      // up to the ballroom
    [12, -4, 5, 'bare'], [26, -4, 5, 'bare'], [13, -2, 3, 'bare'], [27, -2, 3, 'bare'],                   // balconies, piano, bar
    [39, -6, 4, 'bare'], [39, -12, 4, 'bare'], [43, -10, 6, 'bare'],                              // fire escape, awning
    [45, -14, 3, 'bare'], [42, -16, 3, 'bare'], [45, -22, 3, 'bare'],                             // the letters L, E and H
    [20, -4, 3, 'sham'],                                                 // the chandelier
  ],
  crumbles: [[23, 6, 2], [25, 6, 2], [45, -18, 3, 'h-T'], [42, -20, 3, 'h-O']], // boards, the letters T and O
  lifts: [{ a: [35, 0], b: [35, -12], w: 3, speed: 96, pause: 1000, look: 'h-lift', rail: false, rope: ['h-cable', -18] }],
  spikes: [[40, 2, 10, 2]],
  camps: [[2.5, 14], [32.8, 0], [9.1, 6]],
  spawns: [
    ['scavenger', 27, 10, 22, 29.8], ['hound', 25, 14, 20.2, 32.8],       // lobby
    ['hound', 20, 6, 11.2, 22.8], ['hound', 17, 6, 11.2, 22.8], ['scavenger', 16, 6, 14, 22.8], // corridor
    ['scavenger', 41, -6, 39.2, 42.8], ['scavenger', 31, -10, 26.2, 33.8], // along the lift
    ['warden', 29, 14, 21, 32.8], ['crawler', 15.5, 20, 12.2, 19.8], ['crawler', 30, 6, 27.2, 32.8], ['spitter', 32.8, -20, 31.8, 33.8], // foot of the stairs, cellar, top of the stairs, roof
  ],
  fights: [{ room: [13, -8, 17, 8], gates: [[11, -3, 1, 3], [31, -3, 1, 3]], boss: true, waves: [
    [['hound', 18.2, 0, 12.2, 30.8], ['hound', 24.8, 0, 12.2, 30.8]],
    [['scavenger', 13.5, -4, 12.2, 16.8], ['warden', 24.8, 0, 12.2, 30.8]],
    [['chandelier', 21.5, 0, 12.5, 30.5]],
  ] }],
  crates: [[9, 14], [14.5, 20], [18.5, 20], [29, 14], [35.2, 6], [16.5, 0], [28.5, 0], [27, -10], [28.2, -10], [42.2, -12], [10, -20]],
  scrap: [
    [15.5, 12, 1], [16.5, 12, 1], [17.5, 12, 1], [21, 10, 1], [23, 10, 1], [31.5, 8, 1], [24, 5, 1], [25, 5, 1], [26, 5, 1], [9.5, 4, 1], [9.5, 2, 1],
    [20.5, -5, 1], [21.5, -5, 1], [22.5, -5, 1], [36.5, -4, 1], [36.5, -7, 1], [36.5, -10, 1],
    [46.5, -14.6, 1], [43.5, -16.6, 1], [46.5, -18.6, 1], [43.5, -20.6, 1], [46.5, -22, 5],
    [13, 20, 25], [36.6, 6, 25], [15.5, -26, 25],
  ],
  secrets: [[12, 16, 8, 4], [34, 2, 4, 4], [13, -29, 5, 3]],
  gear: [['shotgun', 16.6, 20]],
  notes: [['guests', 25.9, 14], ['quiet', 29, -10]],
  calls: [['fire', [1, 6, 4, 9]], ['roofs', [42, -27, 8, 6]]],
  hints: [[11, 10.3, 'Hold S or Down:\ndrop through', 'Hold down:\ndrop through', 'Pull the stick down:\ndrop through']],
  look: {
    tiles: 'hotel-tiles', sheets: ['hotel-props'], pictures: ['hotel-frame', 'hotel-party', 'hotel-stack', 'hotel-lamp', 'hotel-lamp1'],
    second: [ // dressed stone: everything that is outside
      [0, 14, 8, 8], [6, -20, 2, 31], [3, 9, 3, 1], [6, -20, 33, 2], [21, -24, 4, 4],
      [38, -6, 1, 12], [38, -12, 1, 3], [38, -18, 1, 3], [39, 0, 1, 2], [39, 6, 1, 8], [40, 4, 10, 10],
    ],
    hidden: [[13, -26, 5, 4]], // the water tank
    level: -34, plants: 0.4, standing: [[21, -24, 4, 4]], plain: [0, 1, 3],
    backdrops: [
      ...city(), ...city([-12, -34, 12, 26]),
      room('hotel-cellar', 10, 14, 10, 6),
      room('hotel-lobby', 6, 6, 27, 8),
      room('hotel-corridor', 8, 2, 25, 4),
      room('hotel-stairs', 8, -8, 4, 14),
      room('hotel-linen', 33, 2, 5, 4),
      room('hotel-ballroom', 11, -8, 21, 8),
      room('hotel-shaft', 35, -18, 3, 18),
      room('hotel-liftlobby', 31, -8, 4, 8),
      room('hotel-attic', 25, -14, 10, 4),
    ],
    props: [
      // forecourt
      ['hotel-party', -1.7, 14, { depth: 0.45 }], ['h-railing', 3.4, 14], ['h-urn', 5.2, 14], ['h-porch', 3.5, 14], ['h-lantern', 4.6, 10, { hang: true }],
      ...[4, -4, -12].map((y): Prop => ['h-course', 7, y, { hang: true, depth: 1.21 }]), ['h-ivy', 7, 4.5, { hang: true, depth: 1.22 }], ['h-ivy', 7, -19.6, { hang: true, depth: 1.22, flip: true }],
      ['h-flag', 5.1, 8], ['h-post', 7.2, 14],
      // lobby
      ['h-marble2', 9, 14, { hang: true, depth: 1.16 }], ['h-marble', 22.5, 14, { hang: true, depth: 1.16 }],
      ['h-cart', 16.5, 12, { hang: true, depth: 1.2 }], ['h-palm', 13.6, 14], ['h-cases', 19.4, 14], ['h-chair', 22, 14], ['h-palm', 28, 14, { flip: true }], ['h-stand', 25.2, 14],
      ['h-banister', 24.5, 10], ['h-pendant', 13.2, 7, { hang: true }], ['h-pendant', 20.7, 7, { hang: true }],
      // cellar
      ['h-barrels', 11.6, 20], ['h-cases', 16.6, 20],
      // corridor and closet
      ['h-runner', 15.5, 6, { hang: true, depth: 1.16 }], ['h-runner3', 28.5, 6, { hang: true, depth: 1.16 }],
      ['h-chair', 13, 6, { flip: true }], ['h-crib', 20.4, 6], ['h-palm', 29, 6], ['h-crib', 35.4, 6],
      // ballroom
      ['h-box', 14.5, -4, { hang: true, depth: 1.2 }], ['h-box', 28.5, -4, { hang: true, depth: 1.2 }],
      ['h-piano', 14.5, -2, { hang: true, depth: 1.2 }], ['h-bar', 28.5, -2, { hang: true, depth: 1.2 }],
      ['h-parquet', 21.5, 0, { hang: true, depth: 1.16 }],
      ['hotel-lamp', 21.5, -8, { hang: true, sham: true, peep: 'hotel-lamp1' }], ['h-chair', 18.4, 0], ['h-chair', 24.9, 0, { flip: true }], ['h-debris', 21.8, 0],
      // attic
      ['h-dummy', 26, -10], ['h-cases', 30.6, -10], ['h-pigeons', 32.4, -10],
      // what people have painted on the walls
      ['m-lamp', 7, 10.25, { depth: 1.22 }], ['m-up', 36.5, -5.5, { depth: 0.3 }], ['m-quiet', 27.5, -11.75, { depth: 0.3 }],
      // outside, east
      ['hotel-frame', 44, 4], ['hotel-stack', 50, 4, { depth: 0.45 }],
      ['h-escape', 41, -6, { hang: true, depth: 1.2 }], ['h-escape', 41, -12, { hang: true, depth: 1.2 }], ['h-rails', 41, -6], ['h-rails', 41, -12],
      ['h-awning', 46, -10, { hang: true, depth: 1.2 }], ['h-winframe', 38.5, -6], ['h-winframe', 38.5, -12],
      ['h-L', 46.5, -14, { hang: true, depth: 1.2 }], ['h-E', 43.5, -16, { hang: true, depth: 1.2, flicker: 'h-E0' }], ['h-H', 46.5, -22, { hang: true, depth: 1.2 }],
      ...[-5.9, -11.9, -1, 3].map((y): Prop => ['h-course1', 38.5, y, { hang: true, depth: 1.21 }]),
      // roof
      ['h-tank', 15.5, -20, { depth: 1.1 }], ['h-hut', 23, -20, { depth: 1.17 }], ['h-chimney', 8.4, -20], ['h-aerial', 27.5, -20], ['h-deckchair', 31, -20], ['h-chimney', 35.5, -20], ['h-pigeons', 23, -24], ['h-pigeons', 11.4, -20],
    ],
    lights: [
      ['warm', 4.6, 11, 0.7], ['warm', 9.9, 9.5, 0.9], ['warm', 27.4, 10.5, 0.7], ['warm', 13.2, 8.4, 1.1], ['warm', 20.7, 8.4, 0.5],
      ['warm', 14.7, 16.8, 0.65], ['warm', 12.1, 3.3, 0.55], ['warm', 16.9, 3.3, 0.55], ['warm', 28.4, 3.3, 0.55], ['warm', 35.4, 2.7, 0.7],
      ['warm', 14.7, -3.1, 0.6], ['warm', 28.8, -3.1, 0.6], ['cold', 21.5, -7.5, 1.5], ['cold', 11.9, 7.4, 1.3], ['cold', 25.3, 2.4, 0.8], ['cold', 36.5, -17, 2],
    ],
  },
};
