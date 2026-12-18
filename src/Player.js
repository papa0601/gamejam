import * as Phaser from 'phaser';
import { BODY_HEIGHT, BODY_WIDTH, centerRadius, launchBody, stepBody } from './physics.js';

const JUMP_BUFFER_TIME = 0.1; // 착지 직전에 누른 점프를 기억하는 시간

export const PLAYER_COLOR = 0xbfeaff;

const KEYS = Phaser.Input.Keyboard.KeyCodes;

// physics.js의 body이기도 하다. 위치는 블랙홀 기준(angleAround, radius)이고,
// 화면에 그릴 x, y, rotation은 GameScene이 카메라에 맞춰 정한다.
export class Player extends Phaser.GameObjects.Rectangle {
  constructor(scene) {
    super(scene, 0, 0, BODY_WIDTH, BODY_HEIGHT, PLAYER_COLOR);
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
    return centerRadius(this);
  }

  // 이번 낙하가 시작된 곳에서 내려온 거리(px)
  get drop() {
    return this.peak - this.radius;
  }

  get controls() {
    const held = (keys) => keys.some((key) => key.isDown);
    return { direction: held(this.rightKeys) - held(this.leftKeys), jumpHeld: held(this.jumpKeys) };
  }

  respawn(angle, radius) {
    this.setAlpha(1);
    this.stretch = { x: 1, y: 1 }; // 빨려 들어갈 때 늘어나는 비율
    this.alive = true;
    this.diving = false; // Booster가 정한다
    this.angleAround = angle;
    this.radius = radius;
    this.peak = radius;
    this.speedAround = 0;
    this.fallSpeed = 0; // 블랙홀 쪽이 +
    this.grounded = false;
    this.coyote = 0;
    this.jumpBuffer = 0;
    this.jumpHold = 0;
  }

  step(dt, holeSize) {
    stepBody(this, dt, holeSize, this.controls);
  }

  launch(speed) {
    launchBody(this, speed);
  }

  // 지금 이 속도로 튀어 나가면 그릴 궤적. 누르고 있는 방향키를 계속 누른다고 본다.
  // dtAt(i): i번째 스텝에 흐르는 게임 시간(초)
  // end: 'land'(발판) | 'escape'(탈출) | 'hole'(블랙홀) | 'far'(아직 공중)
  predictLaunch(speed, dtAt, holeSize, escapeRadius, maxSteps) {
    const { angleAround, radius, speedAround, controls } = this;
    const ghost = { angleAround, radius, speedAround, diving: false };
    launchBody(ghost, speed);
    const points = [];
    let apex = 0; // 가장 높이 올라간 곳(몸 중심)
    let end = 'far';
    for (let i = 0; i < maxSteps && end === 'far'; i++) {
      stepBody(ghost, dtAt(i), holeSize, controls);
      points.push({ angle: ghost.angleAround, radius: centerRadius(ghost), rising: ghost.fallSpeed < 0 });
      apex = Math.max(apex, centerRadius(ghost));
      if (ghost.grounded) end = 'land';
      else if (centerRadius(ghost) >= escapeRadius) end = 'escape';
      else if (centerRadius(ghost) <= holeSize) end = 'hole';
    }
    return { points, end, apex };
  }
}
