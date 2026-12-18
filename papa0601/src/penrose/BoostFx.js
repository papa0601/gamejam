import { EFFECT_SCALE } from './tuning.js';

// 펜로즈 부스트의 고리 이펙트. 'penrose-rings' 시트: 0~5 = 모으기(회전), 6~11 = 터지기(퍼짐)
const CHARGE_FRAMES = 6;
const BURST_FRAMES = 6;
const BURST_FRAME_TIME = 0.055; // 초

export class BoostFx {
  // layer: 원점이 블랙홀 중심인 컨테이너. 블랙홀보다 앞, 주인공보다 뒤에 둔다.
  constructor(scene, layer) {
    this.charge = scene.add.sprite(0, 0, 'penrose-rings', 0).setVisible(false);
    this.burst = scene.add.sprite(0, 0, 'penrose-rings', CHARGE_FRAMES).setVisible(false);
    layer.add([this.charge, this.burst]);
    this.reset();
  }

  reset() {
    this.chargeTime = 0;
    this.burstTime = Infinity;
  }

  play({ kind, power }, player) {
    if (kind !== 'penrose') return;
    this.burstTime = 0;
    this.place(this.burst, player.angleAround, player.radius);
    this.burst.setScale(EFFECT_SCALE * (1.3 + 1.5 * power));
  }

  // dt: 실제로 지난 시간(초). 히트스톱이나 슬로우 중에도 이펙트는 움직인다.
  draw(dt, booster, player) {
    const heat = booster.preview ? booster.heat(player) : 0;
    this.chargeTime += dt * (8 + 16 * heat); // 가까울수록 빨리 돈다
    this.charge.setVisible(heat > 0).setFrame(Math.floor(this.chargeTime) % CHARGE_FRAMES);
    this.charge.setScale(EFFECT_SCALE * (1.25 - 0.25 * heat)).setAlpha(Math.min(1, 0.3 + heat));
    this.place(this.charge, player.angleAround, player.centerRadius);

    this.burstTime += dt;
    const frame = Math.floor(this.burstTime / BURST_FRAME_TIME);
    this.burst.setVisible(frame < BURST_FRAMES);
    if (frame < BURST_FRAMES) this.burst.setFrame(CHARGE_FRAMES + frame);
  }

  place(sprite, angle, radius) {
    sprite.setPosition(Math.sin(angle) * radius, -Math.cos(angle) * radius).setRotation(angle);
  }
}
