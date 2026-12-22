import Phaser from 'phaser';
import { GameScene } from './scene';
import { VIEW } from './view';
import { controls } from './controls';
import { T } from './tuning';

const game = new Phaser.Game({
  type: Phaser.AUTO,
  parent: 'game',
  width: VIEW.w, height: VIEW.h,
  backgroundColor: '#0b0d10',
  pixelArt: true,
  banner: false,
  audio: { noAudio: true }, // sounds are synthesised in sfx.ts
  scale: { mode: Phaser.Scale.NONE },
  scene: GameScene,
});

/** Scale by whole physical pixels so the art stays sharp; only use fractions when the window is too small for 2x. */
function fit() {
  const dpr = devicePixelRatio || 1;
  const room = Math.min(innerWidth / VIEW.w, innerHeight / VIEW.h) * dpr;
  const zoom = (room >= 2 ? Math.floor(room) : room) / dpr;
  game.canvas.style.width = `${VIEW.w * zoom}px`;
  game.canvas.style.height = `${VIEW.h * zoom}px`;
  // Wide borders: say how to get rid of them.
  document.getElementById('note')!.hidden = !!document.fullscreenElement || VIEW.w * VIEW.h * zoom * zoom > innerWidth * innerHeight * 0.7;
}
game.events.once('ready', fit);
addEventListener('resize', fit);
document.addEventListener('fullscreenchange', fit);

// Lets automated playtests drive the game. Stripped from the website build.
if (import.meta.env.DEV) Object.assign(window, { proto: { game, controls, T } });
