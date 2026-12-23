// For trying out the bosses: "?boss=2" at the end of the address starts right before the second one, with what most people have built by then.
import { CAMPS, gather } from './level';
import { fresh, storage, type Save } from './save';

const BOSSES: Pick<Save, 'camp' | 'scrap' | 'upgrades' | 'taken' | 'heavy'>[] = [
  { camp: 'hotel:2', scrap: 45, upgrades: { coat: 1, drum: 1 }, taken: ['met:hotel', 'gear:hammer', 'gear:shotgun'], heavy: false },
  { camp: 'glass:1', scrap: 45, upgrades: { coat: 1, drum: 1, kit: 1, sender: 1 }, taken: ['boss:hotel', 'met:glass', 'gear:hammer', 'gear:shotgun', 'gear:bombs'], heavy: false },
  { camp: 'scrapyard:0', scrap: 45, upgrades: { coat: 2, drum: 1, kit: 2, sender: 1, charge: 1 }, taken: ['boss:hotel', 'boss:glass', 'gear:hammer', 'gear:shotgun', 'gear:bombs'], heavy: false },
];

/** Null without such an address. Otherwise nothing is saved, so whatever somebody has reached in earnest stays as it is. */
export function trial(): Save | null {
  const boss = BOSSES[Number(/[?&]boss=(\d)\b/.exec(location.search)?.[1]) - 1];
  if (!boss) return null;
  storage.on = false;
  const at = CAMPS.findIndex(c => c.id === boss.camp), camp = CAMPS[at], here = boss.camp.split(':')[0];
  const met = gather(a => a.spawns, ([, x, y], a, id) => ({ id: `foe:${id}`, before: x + a.x < camp.x || (a.id === here && y >= camp.y) })); // the way through the hotel folds back over itself
  return { ...fresh(), ...boss, camps: CAMPS.slice(1, at + 1).map(c => c.id), cleared: met.filter(m => m.before).map(m => m.id), ms: 5000 };
}

/** Back to the real game, with its own save. */
export const leaveTrial = () => { location.search = location.search.replace(/[?&]boss=\d/, ''); };
