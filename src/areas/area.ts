import type { Box } from '../geom';
import type { Gear } from '../weapons';
import type { Call, NoteId } from '../story';

/** The last two are bosses: see chandelier.ts and begonia.ts. */
export type Kind = 'hound' | 'scavenger' | 'brute' | 'magpie' | 'warden' | 'crawler' | 'spitter' | 'chandelier' | 'begonia';
/** Enemy: kind, x, floor y, and the stretch of floor it never leaves. A magpie hovers over that floor, a crawler hangs from the ceiling above it. */
export type Spawn = [kind: Kind, x: number, floor: number, from: number, to: number];
/**
 * A decoration: picture name, x of its middle, floor y. `hang`: y is its top edge instead. `flicker`: a second picture it jumps to now and then,
 * such as a lamp going out. `sham`: it is the area's boss, or falls with it. Gone once that one has woken. `peep`: a second picture a sham shows for a moment.
 */
export type Prop = [name: string, x: number, floor: number, how?: { flip?: boolean; depth?: number; hang?: boolean; flicker?: string; sham?: true; peep?: string }];

/** One repeating picture behind the action, seen only inside its own area. */
export interface Backdrop {
  image: string;
  /** How much it moves with the camera sideways and up or down: 0 is infinitely far away, 1 moves with the ground. */
  x: number; y?: number;
  /** Row its top edge sits on (when the camera is at the area's `level`, if y is not 1). */
  top: number;
  shift?: number; // px to slide the picture, to line up its best part
  tint?: number;
  drift?: number; // px per second it slides by itself
  alpha?: number;
  front?: boolean; // in front of the action
  /** Only seen through this box, such as the inside of a building. Otherwise it fills the area. */
  only?: Box;
}

export interface Fight {
  /** Starts when the hero is inside this box. The camera stays inside it until the fight is over. */
  room: Box;
  gates: Box[];
  waves: Spawn[][];
  /** The last wave is the area's boss. Whoever has met it before goes straight to it, and once beaten it stays so. One to an area. */
  boss?: true;
}

/**
 * One area of the world. Everything is in 32px tiles. x counts from the area's own left edge;
 * y is shared by the whole world (the street is at y 14) and grows downwards.
 */
export interface Area {
  id: string;
  title: string;
  w: number;
  /** Rows the area covers. The camera stays inside them. */
  rows: [top: number, bottom: number];
  solids: Box[];
  water?: Box[];
  spikes?: Box[];
  /** Jump up through them; hold Down to drop. `bare` ones are not drawn, because a prop shows them. `sham` ones are bare too, and gone once the area's boss has woken. */
  platforms?: [x: number, y: number, w: number, bare?: 'bare' | 'sham'][];
  /**
   * Platforms that travel from a to b and back. `look` is a picture of its own, its top edge on the platform.
   * `rail` is the picture along its path (false for none). `rope` hangs it from a row above: picture, row.
   */
  lifts?: { a: [number, number]; b: [number, number]; w: number; speed?: number; pause?: number; phase?: number; look?: string; rail?: string | false; rope?: [picture: string, top: number] }[];
  /** Fall when stood on. The last value is a picture of its own, its top edge on the platform. */
  crumbles?: [x: number, y: number, w: number, look?: string][];
  /** Steam or sparks that switch on and off. Times in ms. `sham`: broken for good once the area's boss has woken. */
  jets?: { box: Box; on: number; off: number; phase?: number; kind: 'steam' | 'arc'; from: 'left' | 'right' | 'up' | 'down'; sham?: true }[];
  crates?: [x: number, floor: number, scrap?: number][];
  /** Solid until broken. */
  cracked?: Box[];
  scrap?: [x: number, y: number, amount: number][];
  camps?: [x: number, floor: number][];
  /** Weapons to find. */
  gear?: [id: Gear, x: number, floor: number][];
  /** Notes to read. `wall`: pinned to a wall, and y is the middle of the paper. What they say is in story.ts. */
  notes?: [id: NoteId, x: number, y: number, how?: 'wall'][];
  /** What the voice on the radio says when the hero first steps into a box. */
  calls?: [id: Call, at: Box][];
  spawns?: Spawn[];
  fights?: Fight[];
  /** The first time the hero steps into `at`, the boss walks past in the distance: its feet on row `floor`, behind backdrop number `behind`. */
  omen?: { at: Box; floor: number; behind: number };
  /** Hidden corners, counted when the hero first steps in. */
  secrets?: Box[];
  /** Texts in the level. `pad` is shown instead to anyone playing with a gamepad, `touch` to anyone using the on-screen controls. */
  hints?: [x: number, y: number, text: string, pad?: string, touch?: string][];
  look: {
    tiles: string;
    /** Prop sheets in public/art; their slices are the names used in `props`. */
    sheets?: string[];
    /** Whole pictures used as props. */
    pictures?: string[];
    /** Solids drawn with the tile sheet's second material. */
    second?: Box[];
    /** Solids that a prop stands in for, so no tiles are drawn. */
    hidden?: Box[];
    /** Solids that stand on the ground. Its surface runs on beneath them. */
    standing?: Box[];
    /** Columns of the fill row without patches, used deep inside walls. Otherwise the patches line up into stripes there. */
    plain?: number[];
    backdrops: Backdrop[];
    /** Rows that show the backdrops, if not all of them. */
    window?: [top: number, bottom: number];
    /** Tiles the backdrops also show beyond the left and right edges, for open borders between areas. */
    reach?: [left: number, right: number];
    /** Colour of the sky above its picture, for whoever looks over from a higher area next door. */
    above?: number;
    /** Camera row the backdrops are lined up for. */
    level?: number;
    props?: Prop[];
    /** Glow: kind, x, y of its top, and how much to stretch it downwards. */
    lights?: [kind: 'warm' | 'cold', x: number, y: number, tall?: number][];
    /** Share of floor tiles with something growing on them. */
    plants?: number;
    /** Pictures for the crates here, instead of the usual ones. Each about 30 x 30 px. */
    crates?: string[];
  };
}
