import * as Phaser from 'phaser';
import { PLAYER_SCALE } from '../Player.js';
import { EFFECT_SCALE } from './tuning.js';

// 펜로즈 부스트의 이펙트. 'penrose-rings' 시트: 0~5 = 모으기(회전), 6~11 = 터지기(퍼짐)
const CHARGE_FRAMES = 6;
const BURST_FRAMES = 6;
const BURST_FRAME_TIME = 0.055; // 초

const FLASH_TIME = 0.55; // 빛이 번졌다 꺼지는 시간(초)
const WAVE_TIME = 0.7; // 충격파가 퍼지는 시간(초)
const WAVE_SIZE = 240; // 충격파가 퍼지는 거리(px)
const TRAIL_TIME = 0.75; // 잔상을 남기는 시간(초)
const GHOST_EVERY = 0.04; // 잔상의 간격(초)
const GHOST_LIFE = 0.38; // 잔상 하나가 사라지는 시간(초)
const GHOSTS = 10;
const HOT = 0xffd9a8;
const VIOLET = 0xa98bff;
const ADD = Phaser.BlendModes.ADD;

export class BoostFx {
  // layer, behind: 원점이 블랙홀 중심인 컨테이너. layer는 블랙홀보다 앞, behind는 블랙홀에 가려지는 곳
  constructor(scene, layer, behind) {
    this.charge = scene.add.sprite(0, 0, 'penrose-rings', 0).setVisible(false);
    this.burst = scene.add.sprite(0, 0, 'penrose-rings', CHARGE_FRAMES).setVisible(false);
    this.halo = scene.add.image(0, 0, 'glow').setTint(VIOLET).setBlendMode(ADD);
    this.core = scene.add.image(0, 0, 'glow').setTint(HOT).setBlendMode(ADD);
    this.shock = scene.add.graphics().setBlendMode(ADD);
    this.ghosts = Array.from({ length: GHOSTS }, () => scene.add.sprite(0, 0, 'jump', 0).setBlendMode(ADD).setTint(VIOLET));
    behind.add([this.halo, this.shock]); // 빛이 검은 구멍 안까지 번지지 않게
    layer.add([...this.ghosts, this.core, this.charge, this.burst]);
    this.reset();
  }

  reset() {
    this.chargeTime = 0;
    this.burstTime = Infinity;
    this.power = 0;
    this.flare = 0; // 블랙홀이 함께 번쩍이는 정도(0~1)
    this.nextGhost = 0;
    for (const ghost of this.ghosts) ghost.setAlpha(0);
  }

  play({ kind, power }, player) {
    if (kind !== 'penrose') return;
    this.burstTime = 0;
    this.power = power;
    this.nextGhost = 0;
    for (const part of [this.burst, this.halo, this.core, this.shock]) this.place(part, player.angleAround, player.radius);
    this.burst.setScale(EFFECT_SCALE * (1.3 + 1.5 * power));
  }

  // dt: 실제로 지난 시간(초). 히트스톱이나 슬로우 중에도 이펙트는 움직인다.
  // shape: 주인공을 그리는 { x, y } 비율
  draw(dt, booster, player, shape) {
    const heat = booster.preview ? booster.heat(player) : 0;
    this.chargeTime += dt * (8 + 16 * heat); // 가까울수록 빨리 돈다
    this.charge.setVisible(heat > 0).setFrame(Math.floor(this.chargeTime) % CHARGE_FRAMES);
    this.charge.setScale(EFFECT_SCALE * (1.25 - 0.25 * heat)).setAlpha(Math.min(1, 0.3 + heat));
    this.place(this.charge, player.angleAround, player.centerRadius);

    this.burstTime += dt;
    const frame = Math.floor(this.burstTime / BURST_FRAME_TIME);
    this.burst.setVisible(frame < BURST_FRAMES);
    if (frame < BURST_FRAMES) this.burst.setFrame(CHARGE_FRAMES + frame);

    this.drawFlash();
    this.drawTrail(dt, player, shape);
  }

  // 빛 번짐과 충격파. 세게 튈수록 크고 밝다.
  drawFlash() {
    const { power } = this;
    const left = Math.max(0, 1 - this.burstTime / FLASH_TIME);
    this.flare = power * left;
    const grow = 1 + 0.6 * (1 - left);
    this.core.setDisplaySize((90 + 170 * power) * grow, (90 + 170 * power) * grow).setAlpha(left ** 2);
    this.halo.setDisplaySize((260 + 460 * power) * grow, (180 + 300 * power) * grow).setAlpha(0.75 * left * power);

    this.shock.clear();
    const t = this.burstTime / WAVE_TIME;
    if (t >= 1) return;
    const spread = 1 - (1 - t) ** 3;
    for (const [share, color, width] of [[1, VIOLET, 5], [0.72, HOT, 2.5]]) {
      const size = WAVE_SIZE * (0.4 + 0.9 * power) * spread * share;
      this.shock.lineStyle(width * (1 - t), color, 0.9 * (1 - t) * power).strokeEllipse(0, 0, size * 2, size * 1.2);
    }
  }

  // 솟는 동안 몸 뒤에 남는 잔상
  drawTrail(dt, player, shape) {
    for (const ghost of this.ghosts) ghost.alpha = Math.max(0, ghost.alpha - (dt / GHOST_LIFE) * 0.6);
    this.nextGhost -= dt;
    if (this.burstTime > TRAIL_TIME * (0.4 + 0.6 * this.power) || this.nextGhost > 0 || !player.alive || player.grounded) return;
    this.nextGhost = GHOST_EVERY;
    const ghost = this.ghosts.shift();
    this.ghosts.push(ghost);
    this.place(ghost, player.angleAround, player.radius);
    ghost
      .setTexture(player.texture.key, player.frame.name)
      .setOrigin(player.originX, player.originY)
      .setFlipX(player.flipX)
      .setScale(PLAYER_SCALE * shape.x, PLAYER_SCALE * shape.y)
      .setAlpha(0.6 * (0.4 + 0.6 * this.power));
  }

  place(part, angle, radius) {
    part.setPosition(Math.sin(angle) * radius, -Math.cos(angle) * radius).setRotation(angle);
  }
}
