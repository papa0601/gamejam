import * as Phaser from 'phaser';
import { playTone } from '../penrose/sound.js';
import { CALM_SIZE, FAR_GAP, FAR_SPEED, GRACE_TIME, HEAD_START, RISE_SPEED, SWELL_TIME } from './tuning.js';

const { Clamp, Linear, Easing } = Phaser.Math;

// 마지막 추격: 블랙홀이 부풀어 올라 쫓아온다. 표면에 닿으면 죽지만, 그 둘레의 보라색 띠에서는 여전히 펜로즈를 쓸 수 있다.
// size가 블랙홀의 지금 반지름(px)이고, 낙사 판정, 중력, 펜로즈, 그림이 모두 이 값을 쓴다.
export class Chase {
  // platform: 처음 밟으면 추격이 시작되는 발판
  constructor(scene, platform) {
    this.scene = scene;
    this.platform = platform;
    this.calm();
  }

  // 추격 전으로
  calm() {
    this.size = CALM_SIZE;
    this.active = false;
    this.time = 0; // 부풀기 시작한 뒤 지난 시간(초)
  }

  // 죽고 나서 다시 시작할 때. checkpoint: 다시 시작할 발판
  restart(checkpoint) {
    if (!this.active) return;
    this.size = Math.max(CALM_SIZE, checkpoint.home.radius - HEAD_START);
    this.time = SWELL_TIME - GRACE_TIME;
    this.swellFrom = this.swellTo = this.size;
  }

  // 물리 스텝마다 부른다.
  step(dt, player) {
    if (!this.active) {
      if (player.grounded && player.standingOn === this.platform) this.begin();
      return;
    }
    this.time += dt;
    if (this.time < SWELL_TIME) {
      this.size = Linear(this.swellFrom, this.swellTo, Easing.Cubic.InOut(Clamp(this.time / SWELL_TIME, 0, 1)));
      return;
    }
    const far = player.radius - this.size > FAR_GAP;
    this.size += (far ? FAR_SPEED : RISE_SPEED) * dt;
  }

  begin() {
    this.active = true;
    this.time = 0;
    this.swellFrom = this.size;
    this.swellTo = this.platform.home.radius - HEAD_START;
    this.scene.cameras.main.shake(SWELL_TIME * 1000, 0.004);
    playTone(this.scene, 'sawtooth', SWELL_TIME, 38, 90, 0.16);
  }
}
