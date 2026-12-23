# Scavenger

A side-scrolling action game for the browser. A machine has taken the pump that keeps the last dry metro station dry, and you go up through the drowned city to get it back.

Six areas in one long level, seven kinds of enemies, three bosses, ten upgrades to build from the scrap you find, three weapons hidden in secret rooms, and ten notes that tell what happened here.

    npm install
    npm run dev      # play at http://localhost:5188
    npm run build    # makes the website in dist/, ready for any static host

| Action | Keyboard / mouse | Gamepad |
|---|---|---|
| Move | A D or arrows | Stick or d-pad |
| Jump, wall jump | Space, W, Up, Z | A |
| Drop through a ledge | S or Down | Stick or d-pad down |
| Blade (press 3 times) | J, X, left click | X |
| Gun | K, C, right click | Y, right trigger |
| Dodge | L, Shift | B, right bumper |
| Change weapons, once you have found some | Q, mouse wheel | Left bumper |
| Throw a firebomb, once you have found them | G, middle click | Left trigger |
| Workbench, field kit, read a note | E, Enter | D-pad up |
| Pause menu | Esc, P | Start |

On phones and tablets there are on-screen controls: a stick that comes to the left thumb, and buttons for the right one. A button for the workbench, a note or the field kit shows up when it is of use, and two small ones for the weapons once you have found them.

M mute, F full screen. The pause menu also has the volume of the music and the effects, lists the moves you have built and the notes you have read, and opens by itself when another window comes to the front.

Camps save the game in the browser (`localStorage`). "New game" in the pause menu starts over. A boss that has been beaten stays beaten, and whoever falls to one starts again right at it.

To practise a boss, add `?boss=1` to the address for the one in the hotel, `?boss=2` for the glasshouse or `?boss=3` for the last one. That starts right before the fight with a few upgrades and all the weapons found on the way, and saves nothing, so the real game stays where it was. `src/trial.ts` has the details.

## On a phone

    npm run phone    # then open the "Network" address it shows on a phone in the same Wi-Fi

- The game wants the phone held sideways. The first tap also starts full screen, where the browser has it
- iPhones and iPads have no real full screen for web pages. There, tap Share, then "Add to Home Screen", and start the game from its icon
- To try the on-screen controls on a computer, open http://localhost:5188/?touch. The mouse is the finger

## Where things are

- `src/areas/`: one file per area, with its layout, enemies, secrets and look. `area.ts` explains the format, and `src/level.ts` puts the areas in order
- `src/upgrades.ts`: names, prices and texts of the upgrades. What they do is in `src/player.ts`: search for `has('`
- `src/tuning.ts`: movement and combat numbers. With `npm run dev`, T opens sliders for them in the running game
- `src/weapons.ts`: numbers and texts of the hidden weapons
- `src/enemies.ts`: how the enemies and the last boss behave. `src/chandelier.ts` and `src/begonia.ts` are the bosses of the hotel and the glasshouse, and `src/enemy.ts` is what they all share. `src/hazards.ts`: spore clouds, roots and fire
- `src/story.ts`: every word of the story: the pictures at the start and the end, the notes and the radio. Where notes lie and where the radio speaks is in the area files. `src/tale.ts` shows the pictures, `src/radio.ts` the messages, `src/cards.ts` the notes and the weapons found
- `src/world.ts`: lifts, crumbling floors, steam, crates and everything else in the level that changes
- `src/touch.ts`, `src/view.ts`: the on-screen controls, and the size of the picture. The rest of the phone setup is in `src/main.ts`, `index.html` and `public/manifest.webmanifest`
- `src/shop.ts`, `src/screens.ts`, `src/hud.ts`: workbench, menus, and what is drawn over the game
- `src/sfx.ts`, `src/score.ts`, `src/sound/`: see below

## Sound

There are no sound files. The game works out every effect, all the music and the background noise itself while it runs, in a thread of its own. Browsers keep it silent until the first key or tap.

- `src/sfx.ts`: what the rest of the game calls to be heard, and the volumes
- `src/score.ts`: which music plays when, how tense it is, and whatever hums, hisses or burns nearby
- `src/sound/clips.ts`: a recipe for each effect, with how loud it is
- `src/sound/tunes.ts`: the music. Each area has a tune, and so have the story, every boss and the ending. The parts marked `hot` only play in a fight, or once a boss is angry. `band.ts` plays them, `voices.ts` has the instruments
- `src/sound/air.ts`: the background noise and the echo of each area
- `src/sound/studio.ts` makes the sounds, `mixer.ts` plays them. Only `mixer.ts` touches the browser's audio

To hear one while you work on it, `node tools/hear.mjs metro metro.wav` writes it to a file. Without a name it lists all of them.

## Testing

- `node tools/check-level.mjs`: works out every place the hero can reach, and reports camps, scrap, weapons, notes, radio messages or secrets out of reach and spots nobody can get out of. Run it after every change to a layout. `--route` lists the fastest way through
- `node tools/play.mjs "pt.playthrough(1)"`: an automated player plays the whole game and reports times, hits, deaths and purchases. Needs `npm run dev`
- `node tools/play.mjs "await map('street', 'street.png')"`: a whole area as one picture. More examples are at the top of the file

## Art

The Aseprite files in `art/` are the originals. Edit them by hand, then run `art/build.sh` in Git Bash to export what changed.

- `hero`: animations with a layer per body part. `hero-hammer` is the same with the hammer in hand
- `hound`, `scavenger`, `brute`, `magpie`, `warden`, `crawler`, `spitter`, `boss`, `shots`, `spores`, `thrown`, `fire` and `fx`: enemies, projectiles, fire and explosions. Glowing orange always means an attack is coming
- `chandelier` and `chandelier-drop`: the hermit crab and its crystals. `begonia`, `begonia-head` and `begonia-root`: the plant in its pot, its flowers and stems, and its roots. `hotel-lamp` and `glass-begonias` are how both look before they wake up
- `marks`: notes, graffiti and the radio
- `tale-1` to `tale-9`: the pictures of the story. Each has a second layer in front, such as `tale-1f`, and `tale-8l` holds the windows that light up
- `metro-*`, `street-*`, `hotel-*`, `line-*`, `glass-*`: tiles, backdrops and props of each area. The scrapyard uses the street's
- `kit` and `ui`: crates, lifts and other parts every area shares, and the icons, menus and fonts
- `touch` and `icon`: the on-screen controls, and the icon on a phone's home screen
- `art/scripts/lib.lua`: the shared palette and drawing helpers

`art/build.sh redraw <name>` draws a file again from its script and **overwrites hand edits**, for example `redraw boss` or `redraw hotel`.
Keep each character's canvas size, frame order and tag names, because the game relies on them.
Tile sheets are 8 tiles wide. From top to bottom, their rows are: fill, walkable top, underside, edges and plants, hanging growth, decals, second top, second fill, thin platform, crumbling platform.
