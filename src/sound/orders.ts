// What the game and the studio say to each other.
import type { PlaceId } from './air';
import type { ClipId } from './clips';
import type { TuneId } from './tunes';

/** Music and background noise are made in blocks of so many seconds. */
export const BLOCK = 0.5;
/** Samples by which a block runs into the next one while it fades: no joint is ever heard. */
export const LAP = 96;
export type Ask =
  | { ask: 'clips' }
  /** What the walls of a place give back of a clap. */ | { ask: 'echo'; place: PlaceId; rate: number }
  /** The next block of something endless. */ | { ask: 'more'; id: number; tune?: TuneId; place?: PlaceId; rate: number }
  | { ask: 'drop'; id: number };
type Sound = Float32Array<ArrayBuffer>;
export type Tell =
  | { got: 'clip'; id: ClipId; loop: boolean; data: Sound }
  /** `wet`: how much of it is heard. */ | { got: 'echo'; place: PlaceId; wet: number; data: Sound[] }
  /** A tune has four channels: calm left and right, tense left and right. */ | { got: 'block'; id: number; data: Sound[] };
