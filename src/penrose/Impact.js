import * as Phaser from 'phaser';
import { playHit, playPop } from './sound.js';
import { HIT_STOP, HIT_STOP_POWER } from './tuning.js';

// 퐁: 튀어 오르는 순간의 손맛(히트스톱, 화면 흔들림, 줌, 효과음, 몸 찌그러짐). 세게 튈수록 강하다.
export class Impact {
  constructor(scene) {
    this.scene = scene;
    this.freeze = 0; // 남은 히트스톱(초)
  }

  // 물리 스텝마다 먼저 부른다. true면 그 스텝은 멈춘 채 건너뛴다.
  holds(dt) {
    if (this.freeze <= 0) return false;
    this.freeze -= dt;
    return true;
  }

  // result: Booster.step이 돌려준 값. stretch: 몸을 그릴 때 곱하는 { x, y } 비율
  play({ kind, power }, stretch) {
    const { scene } = this;
    const camera = scene.cameras.main;
    const hold = kind === 'penrose' && power >= HIT_STOP_POWER ? Phaser.Math.Linear(...HIT_STOP, power) : 0;
    this.freeze = hold;

    stretch.x = 1 + 0.5 * power; // 납작하게 눌렸다가
    stretch.y = 1 - 0.45 * power;
    scene.tweens.add({ targets: stretch, x: 1, y: 1, delay: hold * 1000, duration: 520, ease: 'Elastic.easeOut' });
    if (kind === 'penrose') {
      playHit(scene);
      // 멈췄다가 풀리는 순간에 흔들림과 소리가 터진다.
      scene.time.delayedCall(hold * 1000, () => {
        camera.shake(120 + 180 * power, 0.003 + 0.011 * power);
        playPop(scene, power);
      });
    }
    if (hold === 0) return;

    // 멈춘 동안 살짝 당겨 보고, 풀리면서 물러난다.
    scene.tweens.killTweensOf(camera);
    scene.tweens.chain({
      targets: camera,
      tweens: [
        { zoom: 1 + 0.09 * power, duration: hold * 1000, ease: 'Quad.easeOut' },
        { zoom: 1, duration: 320, ease: 'Cubic.easeOut' },
      ],
    });
  }

  reset() {
    this.scene.tweens.killTweensOf(this.scene.cameras.main);
    this.scene.cameras.main.setZoom(1);
  }
}
