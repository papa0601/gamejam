import * as Phaser from 'phaser';
import { tidalStretch, tidalWidth } from './gimmicks/tidal.js';
import { JUMP_BUFFER_TIME, centerRadius, launchBody, stepBody } from './physics.js';

export const PLAYER_SCALE = 0.5; // 그림 크기. 충돌 크기(physics.js의 BODY_*)와는 따로다
const FEET = 95 / 96; // 그림에서 발바닥 높이(비율)
const STRIDE = 20; // 걷기 그림 한 장마다 나아가는 거리(px)
const CROUCH_STRIDE = 13; // 웅크려 걷는 그림 한 장마다
// 'jump' 시트의 프레임
const POSE = { idle: 0, crouch: 2, pushOff: 3, rise: 4, tuck: 5, apex: 6, fall: 8 };
const LANDING = [[0.06, 9], [0.15, 10], [0.26, 11]]; // [착지 후 이 시간까지(초), 프레임]
const PUSH_OFF_TIME = 0.06;

const KEYS = Phaser.Input.Keyboard.KeyCodes;

// physics.js의 body이기도 하다. 위치는 블랙홀 기준(angleAround, radius)이고,
// 화면에 그릴 x, y, rotation은 GameScene이 카메라에 맞춰 정한다.
export class Player extends Phaser.GameObjects.Sprite {
  constructor(scene) {
    super(scene, 0, 0, 'jump', POSE.idle);
    scene.add.existing(this);
    this.setOrigin(0.5, FEET);

    const { keyboard } = scene.input;
    this.leftKey = keyboard.addKey(KEYS.A);
    this.rightKey = keyboard.addKey(KEYS.D);
    this.crouchKey = keyboard.addKey(KEYS.S);
    this.jumpKey = keyboard.addKey(KEYS.SPACE); // 공중에서는 부스터 키이기도 하다(Booster.js)
    this.jumpKey.setEmitOnRepeat(false).on('down', () => {
      if (!this.locked) this.jumpBuffer = JUMP_BUFFER_TIME;
    });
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
    if (this.locked) return { direction: 0, jumpHeld: false };
    return { direction: this.rightKey.isDown - this.leftKey.isDown, jumpHeld: this.jumpKey.isDown };
  }

  respawn(angle, radius) {
    this.setAlpha(1);
    this.stretch = { x: 1, y: 1 }; // 빨려 들어갈 때 늘어나는 비율
    this.alive = true;
    this.diving = false; // Booster가 정한다
    this.locked = false; // 연출 중이라 조작할 수 없는지. Opening이 정한다
    this.crouching = false;
    this.squat = 0; // 웅크린 정도(0~1)
    this.glide = null; // 기세대로 흘러가거나 끌려가는 동안의 중력 비율
    this.tilt = 0; // 쓰러져 있을 때 기우는 각도(rad)
    this.standingOn = null;
    this.angleAround = angle;
    this.radius = radius;
    this.peak = radius;
    this.speedAround = 0;
    this.carry = 0; // 움직이는 발판에서 물려받은 속도(px/s)
    this.fallSpeed = 0; // 블랙홀 쪽이 +
    this.grounded = false;
    this.launched = false;
    this.flung = false;
    this.reeling = false; // 중력건에 끌려가는 중인지(GravityGun.js)
    this.coyote = 0;
    this.jumpBuffer = 0;
    this.jumpHold = 0;
    this.walked = 0; // 걸은 거리(px)
    this.inPose = 1; // 땅을 떠나거나 밟은 뒤 지난 시간(초)
    this.setFlipX(false);
  }

  step(dt, holeSize) {
    const { controls, grounded } = this;
    this.squat += (Number(this.crouching) - this.squat) * (1 - Math.exp(-16 * dt));
    stepBody(this, dt, holeSize, controls);
    if (controls.direction !== 0) this.setFlipX(controls.direction < 0);
    this.walked += Math.abs(this.speedAround) * dt;
    this.inPose = this.grounded === grounded ? this.inPose + dt : 0;
  }

  // 그릴 때 곱하는 비율. 블랙홀에 가까울수록 길고 가늘어지고, 웅크리면 원래 크기로 돌아와 낮은 천장 아래로 들어간다.
  shape(holeSize) {
    const tide = 1 + (tidalStretch(this.centerRadius - holeSize) - 1) * Math.cos(this.tilt) ** 2; // 누워 있을 때는 늘어나지 않는다
    return {
      x: this.stretch.x * Phaser.Math.Linear(tidalWidth(tide), 1, this.squat),
      y: this.stretch.y * Phaser.Math.Linear(tide, 1, this.squat),
    };
  }

  // 지금 움직임에 맞는 그림을 고른다. braced: 부스트 직전에 웅크린 순간
  updatePose(braced) {
    if (braced) this.setTexture('jump', POSE.crouch);
    else if (this.crouching) this.setTexture('crouch', Math.floor(this.walked / CROUCH_STRIDE) % 6);
    else if (!this.grounded) this.setTexture('jump', this.airPose());
    else if (Math.abs(this.speedAround) > 20) this.setTexture('walk', Math.floor(this.walked / STRIDE) % 8);
    else this.setTexture('jump', LANDING.find(([until]) => this.inPose < until)?.[1] ?? POSE.idle);
  }

  airPose() {
    if (this.fallSpeed < -250) return this.inPose < PUSH_OFF_TIME ? POSE.pushOff : POSE.rise;
    if (this.fallSpeed < -80) return POSE.tuck;
    return this.fallSpeed < 120 ? POSE.apex : POSE.fall;
  }

  launch(speed) {
    launchBody(this, speed);
  }

  // 지금 이 속도로 튀어 나가면 그릴 궤적. 누르고 있는 방향키를 계속 누른다고 본다.
  // dtAt(i): i번째 스텝에 흐르는 게임 시간(초)
  // isGoal(angle, centerRadius, dt): 스텝마다 차례로 불러, 목표를 이루면 true
  // end: 'land'(발판) | 'goal'(목표) | 'hole'(블랙홀) | 'far'(아직 공중)
  predictLaunch(speed, dtAt, holeSize, isGoal, maxSteps) {
    const { angleAround, radius, speedAround, carry, controls } = this;
    const ghost = { angleAround, radius, speedAround, carry, diving: false };
    launchBody(ghost, speed);
    const points = [];
    let apex = 0; // 가장 높이 올라간 곳(몸 중심)
    let end = 'far';
    let ahead = 0;
    for (let i = 0; i < maxSteps && end === 'far'; i++) {
      ahead += dtAt(i);
      stepBody(ghost, dtAt(i), holeSize, controls, ahead);
      points.push({ angle: ghost.angleAround, radius: centerRadius(ghost), rising: ghost.fallSpeed < 0 });
      apex = Math.max(apex, centerRadius(ghost));
      if (ghost.grounded) end = 'land';
      else if (isGoal(ghost.angleAround, centerRadius(ghost), dtAt(i))) end = 'goal';
      else if (centerRadius(ghost) <= holeSize) end = 'hole';
    }
    return { points, end, apex };
  }
}
