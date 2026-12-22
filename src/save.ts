// Progress kept in the browser between visits.
export interface Save {
  camp: string;                    // id of the last camp reached
  scrap: number;
  upgrades: Record<string, number>; // level bought of each
  taken: string[];                 // crates broken, scrap picked up, walls opened, enemies already paid for
  cleared: string[];               // enemies and fights that stay beaten, because a camp was reached since
  secrets: string[];
  deaths: number;
  ms: number;                      // time played
  won: boolean;
}
const KEY = 'scavenger-save-1';
export const fresh = (): Save => ({ camp: '', scrap: 0, upgrades: {}, taken: [], cleared: [], secrets: [], deaths: 0, ms: 0, won: false });

/** Automated tests turn this off, so they never touch a real save. */
export const storage = { on: true };

export function loadSave(): Save | null {
  try {
    const s = JSON.parse(localStorage.getItem(KEY) ?? 'null');
    return s && typeof s.scrap === 'number' && Array.isArray(s.taken) ? { ...fresh(), ...s } : null;
  } catch { return null; } // storage blocked or damaged: start fresh
}
export function writeSave(s: Save) {
  if (!storage.on) return;
  try { localStorage.setItem(KEY, JSON.stringify(s)); } catch { /* private window or full: the game still works, it just forgets */ }
}
