import * as Phaser from 'phaser';
import { blackHolePull } from './gravity.js';
import { PLATFORMS, isOver } from './rings.js';

// Celeste의 조작 수치(320×180 화면 기준)를 960×540에 맞춰 3배로 키운 값. 단위는 px, 초.
const RUN_SPEED = 270;
const RUN_ACCEL = 3000;
const OVERSPEED_DECEL = 1200; // 최고 속도를 넘었을 때 줄어드는 정도
const AIR_CONTROL = 0.65;
const JUMP_SPEED = 315;
const JUMP_BOOST = 120; // 달리면서 점프할 때 더해지는 수평 속도
const JUMP_HOLD_TIME = 0.2; // 점프를 누르고 있으면 상승이 유지되는 시간
const COYOTE_TIME = 0.1; // 발판에서 떨어진 직후에도 점프할 수 있는 시간
const JUMP_BUFFER_TIME = 0.1; // 착지 직전에 누른 점프를 기억하는 시간
const APEX_SPEED = 120; // 정점 부근에서 점프를 누르고 있으면 중력 절반
const MAX_FALL = 480;
// 잔해를 들고 다이빙하면 떨어진 높이만큼 최고 낙하 속도가 올라간다.
const DIVE_GAIN = 1; // 1px 떨어질 때마다 늘어나는 속도(px/s)
const DIVE_MAX_FALL = 880;

export const PLAYER_COLOR = 0xbfeaff;
const WIDTH = 24;
const HEIGHT = 33;

const KEYS = Phaser.Input.Keyboard.KeyCodes;

const approach = (value, target, step) =>
  value < target ? Math.min(value + step, target) : Math.max(value - step, target);

// 위치는 블랙홀 기준이다: angle(라디안, 오른쪽이 +)과 radius(중심에서 발까지, px).
// 화면에 그릴 x, y, rotation은 GameScene이 카메라에 맞춰 정한다.
export class Player extends Phaser.GameObjects.Rectangle {
  constructor(scene) {
    super(scene, 0, 0, WIDTH, HEIGHT, PLAYER_COLOR);
    scene.add.existing(this);

    const { keyboard } = scene.input;
    this.leftKeys = [KEYS.LEFT, KEYS.A].map((code) => keyboard.addKey(code));
    this.rightKeys = [KEYS.RIGHT, KEYS.D].map((code) => keyboard.addKey(code));
    this.jumpKeys = [KEYS.SPACE, KEYS.C, KEYS.Z].map((code) => keyboard.addKey(code));
    for (const key of this.jumpKeys) {
      key.setEmitOnRepeat(false).on('down', () => (this.jumpBuffer = JUMP_BUFFER_TIME));
    }
  }

  // 블랙홀 중심에서 몸 중심까지의 거리
  get centerRadius() {
    return this.radius + HEIGHT / 2;
  }

  // 이번 낙하가 시작된 곳에서 내려온 거리(px)
  get drop() {
    return this.peak - this.radius;
  }

  respawn(angle, radius) {
    this.setAlpha(1);
    this.stretch = { x: 1, y: 1 }; // 빨려 들어갈 때 늘어나는 비율
    this.alive = true;
    this.diving = false; // 잔해를 들고 있는지. Booster가 정한다
    this.angleAround = angle;
    this.radius = radius;
    this.peak = radius; // 땅을 떠난 뒤 가장 높았던 곳
    this.speedAround = 0;
    this.fallSpeed = 0; // 블랙홀 쪽이 +
    this.grounded = false;
    this.coyote = 0;
    this.jumpBuffer = 0;
    this.jumpHold = 0;
  }

  // 블랙홀 반대 방향으로 튀어 나간다.
  launch(speed) {
    this.fallSpeed = -speed;
    this.peak = this.radius;
    this.grounded = false;
    this.coyote = 0;
    this.jumpBuffer = 0;
    this.jumpHold = 0;
  }

  step(dt, holeSize) {
    this.control(dt, blackHolePull(holeSize, this.centerRadius));
    this.move(dt);
  }

  control(dt, gravity) {
    const held = (keys) => keys.some((key) => key.isDown);
    const direction = held(this.rightKeys) - held(this.leftKeys);
    const jumpHeld = held(this.jumpKeys);

    this.coyote = this.grounded ? COYOTE_TIME : this.coyote - dt;
    this.jumpBuffer -= dt;
    this.jumpHold -= dt;

    const overspeed = direction !== 0 && this.speedAround * direction > RUN_SPEED;
    const accel = (overspeed ? OVERSPEED_DECEL : RUN_ACCEL) * (this.grounded ? 1 : AIR_CONTROL);
    this.speedAround = approach(this.speedAround, direction * RUN_SPEED, accel * dt);

    const nearApex = jumpHeld && Math.abs(this.fallSpeed) < APEX_SPEED;
    const maxFall = this.diving ? Math.min(MAX_FALL + this.drop * DIVE_GAIN, DIVE_MAX_FALL) : MAX_FALL;
    this.fallSpeed = Math.min(this.fallSpeed + gravity * (nearApex ? 0.5 : 1) * dt, maxFall);

    if (this.jumpBuffer > 0 && this.coyote > 0) {
      this.jumpBuffer = 0;
      this.coyote = 0;
      this.jumpHold = JUMP_HOLD_TIME;
      this.speedAround += direction * JUMP_BOOST;
      this.fallSpeed = -JUMP_SPEED;
    } else if (this.jumpHold > 0) {
      if (jumpHeld) this.fallSpeed = -JUMP_SPEED;
      else this.jumpHold = 0;
    }
  }

  move(dt) {
    const before = this.radius;
    this.angleAround += (this.speedAround * dt) / this.radius;
    this.radius -= this.fallSpeed * dt;
    this.peak = Math.max(this.peak, this.radius);
    this.grounded = false;
    if (this.fallSpeed < 0) return;

    // 발판은 위에서 내려올 때만 밟힌다. 아래에서는 뚫고 올라간다.
    for (const platform of PLATFORMS) {
      const crossed = before >= platform.radius && this.radius <= platform.radius;
      if (crossed && isOver(platform, this.angleAround, WIDTH / 2)) {
        this.radius = platform.radius;
        this.peak = platform.radius;
        this.fallSpeed = 0;
        this.grounded = true;
        return;
      }
    }
  }
}
