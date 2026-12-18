import * as Phaser from 'phaser';
import { playTone } from '../penrose/sound.js';
import { STEP } from '../physics.js';
import {
  CATCH_DISTANCE, DRIFT_LIMIT, FIRE_TIME, HOOK_KEY, LINK_DELAY, LINK_TIME, PROMPT_DELAY, PULL_ARC, PULL_TIME,
  SLOW_IN_TIME, SLOW_SCALE,
} from './tuning.js';

// 그래플링 훅을 얻는 장면. 훅의 실제 기능이 아니라 한 번뿐인 연출이다.
//   floating(떠 있음) → offered(잡음, 슬로우, 점선과 버튼) → firing(발사) → pulling(끌려감) → done
// 진짜 훅 코드와 합칠 때는 firing부터를 그 코드로 바꾸면 된다.

const CYAN = 0x34e9ed;
const ROPE_COLOR = 0xd8e6f0;
// 그림 속 기준점(px). asset_test_room/grappling_hook/manifest.json의 compact 값
const BODY = { width: 39, height: 25, gripX: 5, gripY: 18, muzzleX: 38, muzzleY: 11 };
const ITEM = { width: 50, height: 25 };
const HEAD = { width: 13, height: 12, tetherX: 1, tetherY: 6 };
const HAND_HEIGHT = 15; // 발에서 손까지(px)
const GUN_SCALE = 0.8;

const { Clamp, Linear, Easing } = Phaser.Math;

export class HookMoment {
  // spot: 훅이 떠 있는 곳 { angle, radius }, target: 끌려갈 발판
  constructor(scene, spot, target) {
    this.scene = scene;
    this.spot = spot;
    this.target = target;
    const edge = 1 / target.radius;
    this.anchor = { angle: target.start + 16 * edge, radius: target.radius - 5 }; // 갈고리가 걸리는 곳
    this.landing = { angle: target.start + 60 * edge, radius: target.radius + 4 };

    this.glow = scene.add.image(0, 0, 'glow').setTint(CYAN).setBlendMode(Phaser.BlendModes.ADD);
    this.lines = scene.add.graphics();
    this.item = scene.add.image(0, 0, 'grapple-item');
    this.head = scene.add.image(0, 0, 'grapple-head').setOrigin(HEAD.tetherX / HEAD.width, HEAD.tetherY / HEAD.height);
    this.body = scene.add.image(0, 0, 'grapple-body');
    scene.input.keyboard
      .addKey(HOOK_KEY)
      .setEmitOnRepeat(false)
      .on('down', () => (this.pressed = true));
    this.reset();
  }

  reset() {
    this.enter('floating');
    this.timeScale = 1;
    this.clock = 0;
  }

  enter(state) {
    this.state = state;
    this.time = 0; // 이 상태로 지난 실제 시간(초)
    this.pressed = false;
  }

  // 주인공의 조작을 막는 동안인지
  get busy() {
    return this.state === 'offered' || this.state === 'firing' || this.state === 'pulling';
  }

  // 화면에 들어와야 하는 높이(중심에서의 거리)
  get viewReach() {
    return this.busy ? this.target.radius + 60 : 0;
  }

  // 점선이 다 이어져 버튼을 보여 줄 때인지
  get prompting() {
    return this.state === 'offered' && this.time > LINK_DELAY + LINK_TIME + PROMPT_DELAY;
  }

  // 몸 중심이 여기 있으면 훅을 잡는지
  touches(angle, centerRadius) {
    if (this.state !== 'floating') return false;
    const across = Math.sin((angle - this.spot.angle) / 2) * 2 * this.spot.radius;
    return Math.hypot(across, centerRadius - this.spot.radius) <= CATCH_DISTANCE;
  }

  // 물리 스텝마다 부른다. 주인공을 직접 끌고 가는 동안에는 true를 돌려준다(물리를 건너뛴다).
  step(player) {
    this.time += STEP;
    if (this.state === 'floating') {
      if (player.alive && this.touches(player.angleAround, player.centerRadius)) this.catch(player);
    } else if (this.state === 'offered') {
      this.slow(player);
      if (this.time < LINK_DELAY + LINK_TIME) this.pressed = false;
      else if (this.pressed) this.fire();
    } else if (this.state === 'firing') {
      if (this.time >= FIRE_TIME) this.bite(player);
    } else if (this.state === 'pulling') {
      this.pull(player);
    }
    return this.state === 'pulling';
  }

  catch(player) {
    this.enter('offered');
    this.caughtAt = player.radius;
    this.linked = false; // 점선이 뻗기 시작했는지
    player.setFlipX(false);
    playTone(this.scene, 'sine', 0.35, 520, 780, 0.07);
  }

  slow(player) {
    const drift = Clamp(Math.abs(player.radius - this.caughtAt) / DRIFT_LIMIT, 0, 1);
    const eased = Easing.Sine.InOut(Clamp(this.time / SLOW_IN_TIME, 0, 1));
    this.timeScale = Linear(1, SLOW_SCALE, eased) * (eased < 1 ? 1 : 1 - drift);
    if (!this.linked && this.time >= LINK_DELAY) playTone(this.scene, 'triangle', 0.12, 900, 1400, 0.05);
    this.linked = this.time >= LINK_DELAY;
  }

  fire() {
    this.enter('firing');
    playTone(this.scene, 'square', 0.12, 300, 900, 0.06);
  }

  // 갈고리가 걸리는 순간 슬로우가 확 풀린다.
  bite(player) {
    this.enter('pulling');
    this.timeScale = 1;
    this.from = { angle: player.angleAround, radius: player.radius };
    this.scene.cameras.main.shake(140, 0.005);
    playTone(this.scene, 'triangle', PULL_TIME, 180, 720, 0.14);
  }

  pull(player) {
    const t = Clamp(this.time / PULL_TIME, 0, 1);
    const along = Easing.Cubic.In(t) * 0.6 + t * 0.4; // 처음부터 확 당기고 점점 빨라진다
    player.angleAround = Linear(this.from.angle, this.landing.angle, along);
    player.radius = Linear(this.from.radius, this.landing.radius, along) + PULL_ARC * Math.sin(Math.PI * along);
    player.grounded = false;
    player.fallSpeed = -300; // 솟는 자세
    if (t < 1) return;
    player.speedAround = 150;
    player.fallSpeed = 200;
    player.peak = player.radius;
    this.enter('done');
    this.scene.cameras.main.shake(160, 0.006);
    playTone(this.scene, 'sine', 0.22, 160, 50, 0.25);
  }

  draw(dt, player, zoom, project) {
    this.clock += dt;
    this.lines.clear();
    const floating = this.state === 'floating';
    this.item.setVisible(floating);
    this.glow.setVisible(floating || this.state === 'offered');
    this.body.setVisible(!floating && player.alive);
    this.head.setVisible(this.body.visible && this.state !== 'done');
    if (floating) this.drawItem(zoom, project);
    else this.drawGun(player, zoom, project);
  }

  drawItem(zoom, project) {
    const at = project(this.spot.angle, this.spot.radius + 5 * Math.sin(this.clock * 2.2));
    const size = (150 + 25 * Math.sin(this.clock * 3)) * zoom;
    this.item.setPosition(at.x, at.y).setRotation(at.lean - 0.25).setScale(zoom * 1.1);
    this.glow.setPosition(at.x, at.y).setDisplaySize(size, size).setAlpha(0.75);
  }

  drawGun(player, zoom, project) {
    const hand = project(player.angleAround, player.radius + HAND_HEIGHT);
    const anchor = project(this.anchor.angle, this.anchor.radius);
    const scale = zoom * GUN_SCALE;
    this.glow.setPosition(hand.x, hand.y).setDisplaySize(190 * zoom, 190 * zoom).setAlpha(0.5);

    if (this.state === 'done') {
      const { flipX } = player;
      const gripX = flipX ? BODY.width - BODY.gripX : BODY.gripX;
      this.body.setFlipX(flipX).setOrigin(gripX / BODY.width, BODY.gripY / BODY.height);
      this.body.setPosition(hand.x, hand.y).setRotation(hand.lean).setScale(scale);
      return;
    }
    const aim = Math.atan2(anchor.y - hand.y, anchor.x - hand.x);
    const turn = (x, y) => ({
      x: hand.x + (Math.cos(aim) * x - Math.sin(aim) * y) * scale,
      y: hand.y + (Math.sin(aim) * x + Math.cos(aim) * y) * scale,
    });
    const muzzle = turn(BODY.muzzleX - BODY.gripX, BODY.muzzleY - BODY.gripY);
    this.body.setFlipX(false).setOrigin(BODY.gripX / BODY.width, BODY.gripY / BODY.height);
    this.body.setPosition(hand.x, hand.y).setRotation(aim).setScale(scale);

    const flight = { offered: 0, firing: Clamp(this.time / FIRE_TIME, 0, 1), pulling: 1 }[this.state];
    const tip = { x: Linear(muzzle.x, anchor.x, flight), y: Linear(muzzle.y, anchor.y, flight) };
    this.head.setPosition(tip.x, tip.y).setRotation(aim).setScale(scale * 1.2);
    if (flight > 0) {
      this.lines.lineStyle(Math.max(1.5, 2.5 * zoom), ROPE_COLOR, 1).lineBetween(muzzle.x, muzzle.y, tip.x, tip.y);
    }
    if (this.state !== 'pulling') this.drawLink(muzzle, anchor, zoom);
  }

  // 총구에서 발판까지 팍 이어지는 점선과, 발판에 맺히는 조준 표시
  drawLink(from, to, zoom) {
    const since = this.state === 'offered' ? this.time - LINK_DELAY : Infinity;
    if (since <= 0) return;
    const reach = Easing.Cubic.Out(Clamp(since / LINK_TIME, 0, 1));
    const length = Math.hypot(to.x - from.x, to.y - from.y);
    const gap = 13;
    this.lines.fillStyle(CYAN, 1);
    for (let along = (this.clock * 60) % gap; along < length * reach; along += gap) {
      const t = along / length;
      this.lines.fillCircle(Linear(from.x, to.x, t), Linear(from.y, to.y, t), 2.6);
    }
    if (reach < 1) return;

    const settle = Easing.Back.Out(Clamp((since - LINK_TIME) / 0.25, 0, 1));
    const size = (Linear(60, 22, settle) + 2 * Math.sin(this.clock * 8)) * Math.max(zoom, 0.8);
    const corner = size * 0.45;
    this.lines.lineStyle(3, CYAN, 1);
    for (const [sx, sy] of [[-1, -1], [1, -1], [1, 1], [-1, 1]]) {
      const x = to.x + sx * size;
      const y = to.y + sy * size;
      this.lines.lineBetween(x, y, x - sx * corner, y).lineBetween(x, y, x, y - sy * corner);
    }
  }
}
