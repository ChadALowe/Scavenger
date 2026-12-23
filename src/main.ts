import Phaser from 'phaser';
import { GameScene } from './scene';
import { POCKET, VIEW, WIDEST } from './view';
import { controls } from './controls';
import { clamp } from './geom';
import { EDGE, safeArea } from './touch';
import { T } from './tuning';

/** On a phone the picture is as wide as the screen. A tablet is too square for that and gets bars above and below. */
const shape = () => { if (POCKET) VIEW.w = 2 * Math.round(clamp(innerWidth / innerHeight * VIEW.h, 640, WIDEST) / 2); };
shape();

const game = new Phaser.Game({
  type: Phaser.AUTO,
  parent: 'game',
  width: VIEW.w, height: VIEW.h,
  backgroundColor: '#0b0d10',
  pixelArt: true,
  banner: false,
  audio: { noAudio: true }, // the game makes its own: see sfx.ts
  scale: { mode: Phaser.Scale.NONE },
  scene: GameScene,
});

/** Scale by whole physical pixels so the art stays sharp; only use fractions when the window is too small for 2x, and on phones, to fill the screen. */
function fit() {
  shape();
  const dpr = devicePixelRatio || 1, { canvas } = game;
  const room = Math.min(innerWidth / VIEW.w, innerHeight / VIEW.h) * dpr, whole = Math.max(1, Math.round(room));
  const zoom = (POCKET ? (Math.abs(room / whole - 1) < 0.015 ? whole : room) : room >= 2 ? Math.floor(room) : room) / dpr;
  if (POCKET) {
    const safe = safeArea(), bar = Math.max(0, innerWidth - VIEW.w * zoom) / 2, side = (inset: number) => Math.round(Math.max(10, inset - bar) / zoom);
    VIEW.left = side(safe.left); VIEW.right = side(Math.max(safe.right, EDGE.side)); // the pause button
  }
  if (canvas.width !== VIEW.w) game.scale.resize(VIEW.w, VIEW.h);
  canvas.style.width = `${VIEW.w * zoom}px`;
  canvas.style.height = `${VIEW.h * zoom}px`;
  // Wide borders: say how to get rid of them.
  document.getElementById('note')!.hidden = POCKET || !!document.fullscreenElement || VIEW.w * VIEW.h * zoom * zoom > innerWidth * innerHeight * 0.7;
  (game.scene.getScene('game') as GameScene | null)?.refit();
}
game.events.once('ready', fit);
/** Some phones still give the old size right after they are turned. */
const refit = () => { fit(); if (POCKET) setTimeout(fit, 300); };
addEventListener('resize', refit);
addEventListener('orientationchange', refit);
document.addEventListener('fullscreenchange', refit);

// Lets automated playtests drive the game. Stripped from the website build.
if (import.meta.env.DEV) Object.assign(window, { proto: { game, controls, T } });
