import * as Phaser from 'phaser';
import { GameScene } from './scenes/GameScene.js';

export const game = new Phaser.Game({
  type: Phaser.WEBGL, // 블랙홀 셰이더에 WebGL이 필요하다
  parent: 'game',
  width: 960,
  height: 540,
  backgroundColor: '#0b0e1a',
  scale: { mode: Phaser.Scale.FIT, autoCenter: Phaser.Scale.CENTER_BOTH },
  scene: GameScene,
});
