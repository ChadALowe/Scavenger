// Progress kept in the browser between visits.
import { clamp } from './geom';
import { UPGRADES } from './upgrades';

export interface Save {
  camp: string;                    // id of the camp rested at last
  camps: string[];                 // every camp reached so far
  scrap: number;
  upgrades: Record<string, number>; // level bought of each
  taken: string[];                 // crates broken, scrap picked up, walls opened, enemies already paid for
  cleared: string[];               // enemies and fights that stay beaten, because a camp was reached since
  secrets: string[];
  heavy: boolean;                  // the heavy weapons are in hand
  edition: number;                 // 2 since there are weapons and notes to find: see handOver
  deaths: number;
  ms: number;                      // time played
}
export const SAVE_KEY = 'scavenger-save-1';
const EDITION = 2;
export const fresh = (): Save => ({ camp: '', camps: [], scrap: 0, upgrades: {}, taken: [], cleared: [], secrets: [], heavy: false, edition: EDITION, deaths: 0, ms: 0 });

/** Automated tests turn this off, so they never touch a real save. */
export const storage = { on: true };

/** Whether a stored value is the same kind of thing as `blank`. */
const fits = (v: unknown, blank: unknown) => Array.isArray(blank) ? Array.isArray(v) && v.every(x => typeof x === 'string')
  : typeof blank === 'number' ? Number.isFinite(v) && (v as number) >= 0 : typeof v === typeof blank && v !== null && !Array.isArray(v);

/** A damaged save must never stop the game: any part of it that makes no sense starts fresh. */
export function loadSave(): Save | null {
  try {
    const found = JSON.parse(localStorage.getItem(SAVE_KEY) ?? 'null');
    if (typeof found !== 'object' || !found) return null;
    const save = Object.fromEntries(Object.entries(fresh()).map(([k, blank]) => [k, fits(found[k], blank) ? found[k] : blank])) as unknown as Save;
    save.edition = Number(found.edition) || 0;
    save.upgrades = Object.fromEntries(UPGRADES.map(u => [u.id, clamp(Math.floor(Number(save.upgrades[u.id])) || 0, 0, u.levels.length)]));
    return save;
  } catch { return null; } // storage blocked, or not even readable
}

/**
 * Saves from before there were weapons and notes to find. Nobody can climb back down from the High Line, so whoever is
 * beyond it gets what lies on the way there. True if this one did.
 */
export function handOver(s: Save) {
  // The first game with weapons and notes did not write its edition yet. It is known by the first call on the radio, which nobody can miss.
  const old = s.edition < EDITION && !s.taken.includes('radio:hello') && /^(line|glass|scrapyard):/.test(s.camp);
  s.edition = EDITION;
  if (old) s.taken = [...new Set([...s.taken, 'gear:hammer', 'gear:shotgun', ...['rota', 'hammer', 'door', 'guests', 'quiet'].map(id => `note:${id}`)])];
  return old;
}

export function writeSave(s: Save) {
  if (!storage.on) return;
  try { localStorage.setItem(SAVE_KEY, JSON.stringify(s)); } catch { /* private window or full: the game still works, it just forgets */ }
}
