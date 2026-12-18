import * as Phaser from 'phaser';
import { playAlarm, playTone } from '../penrose/sound.js';
import { PLATFORMS, findPlatform } from '../rings.js';
import { CALM_SIZE, FAR_GAP, FAR_SPEED, GRACE_TIME, STAGES, SWELL_TIME, WARN_TIME } from './tuning.js';

const { Clamp, Linear, Easing } = Phaser.Math;

// 마지막 추격: 경고한 뒤 블랙홀이 부풀어 올라 쫓아온다. 표면에 닿으면 죽지만, 그 둘레의 보라색 띠에서는 여전히 펜로즈를 쓸 수 있다.
// size가 블랙홀의 지금 반지름(px)이고, 낙사 판정, 중력, 펜로즈, 그림이 모두 이 값을 쓴다.
export class Chase {
  constructor(scene) {
    this.scene = scene;
    this.stages = STAGES.map((stage) => ({ ...stage, order: PLATFORMS.indexOf(findPlatform(stage.from)) }));
    this.platform = findPlatform(STAGES[0].from); // 처음 밟으면 추격이 시작되는 발판
    this.calm();
  }

  // 추격 전으로
  calm() {
    this.size = CALM_SIZE;
    this.active = false;
    this.warning = 0; // 남은 경고 시간(초)
    this.time = 0; // 부풀기 시작한 뒤 지난 시간(초)
    this.stage = this.stages[0];
  }

  // 죽고 나서 다시 시작할 때. checkpoint: 다시 시작할 발판
  restart(checkpoint) {
    if (!this.active) return;
    this.stage = this.stageAt(checkpoint);
    this.size = Math.max(CALM_SIZE, checkpoint.home.radius - this.stage.headStart);
    this.warning = 0;
    this.time = SWELL_TIME - GRACE_TIME;
    this.swellFrom = this.swellTo = this.size;
  }

  // 경고가 시작되고 다 부풀 때까지인지
  get swelling() {
    return this.active && this.time < SWELL_TIME && this.swellTo > this.size + 4;
  }

  stageAt(checkpoint) {
    const order = PLATFORMS.indexOf(checkpoint);
    return this.stages.findLast((stage) => stage.order <= order) ?? this.stages[0];
  }

  // 물리 스텝마다 부른다.
  step(dt, player, checkpoint) {
    if (!this.active) {
      if (player.grounded && player.standingOn === this.platform) this.begin();
      return;
    }
    if (this.warning > 0) {
      this.warning -= dt;
      if (this.warning <= 0) this.swell();
      return;
    }
    this.stage = this.stageAt(checkpoint);
    this.time += dt;
    if (this.time < SWELL_TIME) {
      this.size = Linear(this.swellFrom, this.swellTo, Easing.Cubic.InOut(Clamp(this.time / SWELL_TIME, 0, 1)));
      return;
    }
    const far = player.radius - this.size > FAR_GAP;
    this.size += (far ? FAR_SPEED : this.stage.rise) * dt;
  }

  // 경고를 시작한다. 블랙홀은 아직 그대로다.
  begin() {
    this.active = true;
    this.warning = WARN_TIME;
    this.time = 0;
    this.swellFrom = this.size;
    this.swellTo = this.platform.home.radius - this.stage.headStart;
    this.scene.cameras.main.shake(WARN_TIME * 1000, 0.0015);
    playAlarm(this.scene, WARN_TIME);
  }

  swell() {
    this.scene.cameras.main.shake(SWELL_TIME * 1000, 0.005);
    playTone(this.scene, 'sawtooth', SWELL_TIME, 38, 90, 0.16);
  }
}
