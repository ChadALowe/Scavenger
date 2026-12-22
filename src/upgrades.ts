// What can be built at a workbench, what it costs, and what it does to the hero's numbers.
// What the other upgrades do is in player.ts: search for has('<id>').
import { T } from './tuning';

/** `{use}` in a text stands for the button, which depends on what the player holds. */
export interface Upgrade { id: string; name: string; text: string; levels: { price: number; text: string }[] }
export const UPGRADES: Upgrade[] = [
  { id: 'sender', name: 'Return to sender', text: 'A sprung crossguard. Shots you knock back chase whoever fired them.', levels: [
    { price: 20, text: 'Returned shots home in and hit much harder.' },
    { price: 45, text: 'Each one loads 2 shells, and shockwaves can be sent back too.' }] },
  { id: 'charge', name: 'Powder charge', text: 'A shell clamped to the back of the blade.', levels: [
    { price: 50, text: 'The third swing burns a shell and blasts everyone in front of you, armour or not.' }] },
  { id: 'plunge', name: 'Plunge', text: 'Down and attack in the air: drop blade first.', levels: [
    { price: 40, text: 'Hits hard, cracks armour open, and throws you clear again.' }] },
  { id: 'slip', name: 'Slipstream', text: 'Razor wire, sewn along the hem of the coat.', levels: [
    { price: 25, text: 'Dodging through enemies cuts them.' },
    { price: 50, text: 'Dodge something at the last moment: dodge again at once, and your next swing is the heavy one.' }] },
  { id: 'kick', name: 'Kick plates', text: 'Tread from a truck tyre, nailed to your boots.', levels: [
    { price: 20, text: 'Jumping off a wall gives your air dodge back.' }] },
  { id: 'drum', name: 'Drum magazine', text: 'A film tin that feeds the pistol.', levels: [
    { price: 20, text: '3 more shells.' },
    { price: 40, text: 'Dodge something at the last moment to load 2 shells.' }] },
  { id: 'breach', name: 'Breach round', text: 'Hold Shoot, then let go.', levels: [
    { price: 50, text: 'One heavy shot for 3 shells. Goes through armour, and through everyone in line.' }] },
  { id: 'wind', name: 'Second wind', text: 'Spite, mostly.', levels: [
    { price: 40, text: 'Lost health stays pale for a moment. Land 4 blade hits in time to win one back.' }] },
  { id: 'coat', name: 'Plated coat', text: 'Road signs, sewn into the lining.', levels: [
    { price: 30, text: '1 more health.' }, { price: 45, text: '1 more health.' }, { price: 65, text: '1 more health.' }] },
  { id: 'kit', name: 'Field kit', text: 'Press {use} away from a camp to patch yourself up. Camps refill it.', levels: [
    { price: 30, text: 'Restores 2 health, once.' }, { price: 45, text: 'Enough for twice.' }] },
];

/** The hero's numbers with everything built so far. */
export interface Stats { maxHp: number; maxAmmo: number; kits: number }
export function statsFor(have: Record<string, number>): Stats {
  const n = (id: string) => have[id] ?? 0;
  return { maxHp: T.maxHp + n('coat'), maxAmmo: T.maxAmmo + (n('drum') ? 3 : 0), kits: n('kit') };
}
/** Price of the next level, or null when there is none left. */
export const priceOf = (u: Upgrade, have: Record<string, number>) => u.levels[have[u.id] ?? 0]?.price ?? null;
