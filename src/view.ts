/** Size of the picture in game pixels. The page scales it up. On a phone it is as wide as the screen: see measure() in main.ts. */
export const VIEW = {
  w: 640, h: 360,
  /** Kept free at the sides of a phone, for round corners, cameras and the pause button. */
  left: 0, right: 0,
};
export const WIDEST = 900;

/** `?touch` in the address shows the on-screen controls on a computer too. The mouse is the finger. */
export const PRETEND = /[?&]touch\b/.test(location.search);
/** A phone or a tablet. */
export const POCKET = PRETEND || (matchMedia('(pointer: coarse)').matches && navigator.maxTouchPoints > 0);
/** Matches while a phone is held upright, which is too narrow to play. index.html has the same rule. */
export const UPRIGHT = matchMedia('(orientation: portrait) and (pointer: coarse) and (max-width: 600px)');
