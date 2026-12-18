import * as Phaser from 'phaser';
import { playTone } from '../penrose/sound.js';
import { STEP } from '../physics.js';
import { EdgeBlur } from './EdgeBlur.js';
import {
  AIM_SLACK, BLUR_IN_TIME, BLUR_OUT_TIME, CATCH_DISTANCE, FIRE_TIME, GLIDE_GRAVITY, GLIDE_SPEED, LINK_DELAY, LINK_TIME,
  MAGNET_RANGE, MAGNET_SPEED, PROMPT_DELAY, PULL_ARC, PULL_TIME, SLOW_IN_TIME, SLOW_SCALE,
} from './tuning.js';

// 그래플링 훅을 얻는 장면. 훅의 실제 기능이 아니라 한 번뿐인 연출이다.
//   floating(떠 있음, 가까이 가면 끌려옴) → offered(잡음, 슬로우, 점선과 커서 시연) → firing(발사) → pulling(끌려감) → done
// offered 동안 마우스로 조준하고, 발판 쪽을 향한 채 좌클릭하면 발사한다.
// 진짜 훅 코드와 합칠 때는 firing부터를 그 코드로 바꾸면 된다.

const CYAN = 0x34e9ed;
const ROPE_COLOR = 0xd8e6f0;
// 그림 속 기준점(px). asset_test_room/grappling_hook/manifest.json의 compact 값
const BODY = { width: 39, height: 25, gripX: 5, gripY: 18, muzzleX: 38, muzzleY: 11 };
const ITEM = { width: 50, height: 25 };
const HEAD = { width: 13, height: 12, tetherX: 1, tetherY: 6 };
const HAND_HEIGHT = 15; // 발에서 손까지(px)
const GUN_SCALE = 0.8;
const GLIDE_LIFT = 1400; // 떨어지다 잡았을 때 떠오르는 가속(px/s²)
const GLIDE_STOP = 0.28; // 흘러가다 목표 발판에 이만큼 가까워지면 옆으로는 멈춘다(rad)
const RETURN_SPEED = 90; // 놓친 훅이 제자리로 돌아가는 빠르기(px/s)

const { Clamp, Linear, Easing } = Phaser.Math;

const angleTo = (from, to) => Math.atan2(to.y - from.y, to.x - from.x);

// 블랙홀 기준 위치 사이의 거리(px)
const distanceBetween = (a, b) =>
  Math.hypot(2 * a.radius * Math.sin((a.angle - b.angle) / 2), a.radius - b.radius);

// item을 goal 쪽으로 step(px)만큼 옮긴다.
function moveToward(item, goal, step) {
  const distance = distanceBetween(item, goal);
  const t = distance > step ? step / distance : 1;
  item.angle += (goal.angle - item.angle) * t;
  item.radius += (goal.radius - item.radius) * t;
}

// 자석: 훅이 hand 쪽으로 끌려온다. 끌리는 정도(0~1)를 돌려주고, 범위 밖이면 0이다.
function attract(item, hand, dt) {
  const near = 1 - distanceBetween(item, hand) / MAGNET_RANGE;
  if (near <= 0) return 0;
  moveToward(item, hand, MAGNET_SPEED * (0.4 + 0.6 * near) * dt);
  return near;
}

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
    scene.input.on('pointermove', () => (this.mouseMoved = true));
    scene.input.on('pointerdown', (pointer) => {
      if (!pointer.leftButtonDown()) return;
      this.mouseMoved = true;
      this.clicked = true;
    });
    this.edgeBlur = new EdgeBlur(scene);
    this.reset();
  }

  reset() {
    this.enter('floating');
    this.timeScale = 1;
    this.clock = 0;
    this.aimPath = null;
    this.place = { ...this.spot }; // 떠 있는 훅의 지금 위치
    this.pulled = 0; // 주인공에게 끌려오는 정도(0~1)
    this.blur = 0; // 테두리 블러가 들어온 정도(0~1)
    this.edgeBlur.set(0);
  }

  enter(state) {
    this.state = state;
    this.time = 0; // 이 상태로 지난 실제 시간(초)
    this.clicked = false;
    this.mouseMoved = false; // 마우스를 움직이기 전에는 발판을 겨눈 채로 둔다
    this.reticle = null; // 플레이어가 마우스로 겨눈 화면 위치
    this.missed = Infinity; // 빗나간 클릭 뒤로 지난 시간(초)
    this.scene.input.setDefaultCursor(state === 'offered' ? 'none' : 'default');
  }

  // 주인공의 조작을 막는 동안인지
  get busy() {
    return this.state === 'offered' || this.state === 'firing' || this.state === 'pulling';
  }

  // 화면에 들어와야 하는 높이(중심에서의 거리)
  get viewReach() {
    return this.busy ? this.target.radius + 60 : 0;
  }

  // 점선이 다 이어져 조작을 시연할 때인지
  get prompting() {
    return this.state === 'offered' && this.time > LINK_DELAY + LINK_TIME + PROMPT_DELAY;
  }

  // 궤적 미리보기용. 날아가는 동안의 몸 중심 위치를 차례로 주면, 훅이 끌려와 잡히는 순간 true를 돌려준다.
  foresee() {
    if (this.state !== 'floating') return () => false;
    const item = { ...this.place };
    return (angle, radius, dt) => {
      attract(item, { angle, radius }, dt);
      return distanceBetween(item, { angle, radius }) <= CATCH_DISTANCE;
    };
  }

  // 물리 스텝마다 부른다. 주인공을 직접 끌고 가는 동안에는 true를 돌려준다(물리를 건너뛴다).
  // dt = 이번 스텝에 흐르는 게임 시간(초)
  step(dt, player) {
    this.time += STEP;
    if (this.state === 'floating') {
      this.float(dt, player);
    } else if (this.state === 'offered') {
      if (player.alive) this.slow(player);
    } else if (this.state === 'firing') {
      if (this.time >= FIRE_TIME) this.bite(player);
    } else if (this.state === 'pulling') {
      this.pull(player);
    }
    return this.state === 'pulling';
  }

  float(dt, player) {
    const hand = { angle: player.angleAround, radius: player.centerRadius };
    this.pulled = player.alive ? attract(this.place, hand, dt) : 0;
    if (this.pulled === 0) moveToward(this.place, this.spot, RETURN_SPEED * dt);
    else if (distanceBetween(this.place, hand) <= CATCH_DISTANCE) this.catch(player);
  }

  catch(player) {
    this.enter('offered');
    this.linked = false; // 점선이 뻗기 시작했는지
    player.fallSpeed = Math.max(player.fallSpeed, -GLIDE_SPEED[1]);
    player.glide = GLIDE_GRAVITY; // 날아가던 기세 그대로 흘러간다
    player.setFlipX(false);
    playTone(this.scene, 'sine', 0.35, 520, 780, 0.07);
  }

  slow(player) {
    if (this.time < SLOW_IN_TIME && player.fallSpeed > -GLIDE_SPEED[0]) {
      player.fallSpeed = Math.max(player.fallSpeed - GLIDE_LIFT * STEP, -GLIDE_SPEED[0]);
    }
    if (this.target.start - player.angleAround < GLIDE_STOP) player.speedAround *= 0.97;
    this.timeScale = Linear(1, SLOW_SCALE, Easing.Sine.InOut(Clamp(this.time / SLOW_IN_TIME, 0, 1)));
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
    player.glide = null;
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
    this.missed += dt;
    const floating = this.state === 'floating';
    this.item.setVisible(floating);
    this.glow.setVisible(floating || this.state === 'offered');
    this.body.setVisible(!floating && player.alive);
    this.head.setVisible(this.body.visible && this.state !== 'done');
    if (floating) this.drawItem(zoom, project);
    else if (player.alive) this.drawGun(player, zoom, project);
    this.drawBlur(dt, player, project);
  }

  drawBlur(dt, player, project) {
    const change = this.state === 'offered' ? dt / BLUR_IN_TIME : -dt / BLUR_OUT_TIME;
    this.blur = Clamp(this.blur + change, 0, 1);
    this.edgeBlur.set(
      Easing.Sine.InOut(this.blur),
      project(player.angleAround, player.centerRadius),
      project(this.anchor.angle, this.anchor.radius),
    );
  }

  drawItem(zoom, project) {
    // 끌려올수록 밝아지고 잘게 떨린다.
    const { pulled } = this;
    const at = project(this.place.angle, this.place.radius + 5 * Math.sin(this.clock * 2.2) * (1 - pulled));
    const shiver = pulled > 0 ? 1 + 2.5 * pulled : 0;
    const x = at.x + shiver * Math.sin(this.clock * 95);
    const y = at.y + shiver * Math.sin(this.clock * 120 + 1);
    const size = (150 + 25 * Math.sin(this.clock * 3) + 150 * pulled) * zoom;
    const lean = at.lean - 0.25 + 0.05 * shiver * Math.sin(this.clock * 80);
    this.item.setPosition(x, y).setRotation(lean).setScale(zoom * (1.1 + 0.15 * pulled));
    this.glow.setPosition(x, y).setDisplaySize(size, size).setAlpha(0.75 + 0.25 * pulled);
  }

  drawGun(player, zoom, project) {
    const hand = project(player.angleAround, player.radius + HAND_HEIGHT);
    const anchor = project(this.anchor.angle, this.anchor.radius);
    const scale = zoom * GUN_SCALE;
    this.glow.setPosition(hand.x, hand.y).setDisplaySize(190 * zoom, 190 * zoom).setAlpha(0.5);

    if (this.state === 'done') {
      const { flipX } = player;
      const gripX = flipX ? BODY.width - BODY.gripX : BODY.gripX;
      this.body.setFlip(flipX, false).setOrigin(gripX / BODY.width, BODY.gripY / BODY.height);
      this.body.setPosition(hand.x, hand.y).setRotation(hand.lean).setScale(scale);
      return;
    }
    const aim = this.state === 'offered' ? this.takeAim(hand, project) : angleTo(hand, anchor);
    const turn = (x, y) => ({
      x: hand.x + (Math.cos(aim) * x - Math.sin(aim) * y) * scale,
      y: hand.y + (Math.sin(aim) * x + Math.cos(aim) * y) * scale,
    });
    // 왼쪽을 겨누면 총이 거꾸로 서지 않게 위아래를 뒤집는다.
    const flipped = Math.cos(aim) < 0;
    const gripY = flipped ? BODY.height - BODY.gripY : BODY.gripY;
    const muzzleY = flipped ? BODY.height - BODY.muzzleY : BODY.muzzleY;
    const muzzle = turn(BODY.muzzleX - BODY.gripX, muzzleY - gripY);
    this.body.setFlip(false, flipped).setOrigin(BODY.gripX / BODY.width, gripY / BODY.height);
    this.body.setPosition(hand.x, hand.y).setRotation(aim).setScale(scale);

    const flight = { offered: 0, firing: Clamp(this.time / FIRE_TIME, 0, 1), pulling: 1 }[this.state];
    const tip = { x: Linear(muzzle.x, anchor.x, flight), y: Linear(muzzle.y, anchor.y, flight) };
    this.head.setPosition(tip.x, tip.y).setRotation(aim).setScale(scale * 1.2);
    if (flight > 0) {
      this.lines.lineStyle(Math.max(1.5, 2.5 * zoom), ROPE_COLOR, 1).lineBetween(muzzle.x, muzzle.y, tip.x, tip.y);
    }
    if (this.state !== 'pulling') this.drawLink(muzzle, anchor, zoom);
  }

  // 총을 겨눌 화면 각도. 좌클릭이 들어와 있으면 여기서 맞았는지 판정한다.
  takeAim(hand, project) {
    const spots = [this.anchor.angle, (this.anchor.angle + this.target.end) / 2, this.target.end];
    const targets = spots.map((angle) => angleTo(hand, project(angle, this.anchor.radius)));
    const { activePointer } = this.scene.input;
    const mouse = this.scene.cameras.main.getWorldPoint(activePointer.x, activePointer.y);
    this.reticle = this.mouseMoved ? mouse : null;
    const aim = this.mouseMoved ? angleTo(hand, mouse) : targets[0];
    const off = Math.min(...targets.map((angle) => Math.abs(Phaser.Math.Angle.Wrap(aim - angle))));
    this.onTarget = off <= Phaser.Math.DegToRad(AIM_SLACK);

    const ready = this.time >= LINK_DELAY + LINK_TIME;
    if (this.clicked && ready) {
      if (this.onTarget) this.fire();
      else this.miss();
    }
    this.clicked = false;
    return aim;
  }

  // 엉뚱한 곳을 쏘면 조준 표시만 흔들어 어디를 겨눌지 다시 알려 준다.
  miss() {
    this.missed = 0;
    playTone(this.scene, 'square', 0.08, 160, 110, 0.04);
  }

  // 총구에서 발판까지 팍 이어지는 점선과 조준선. 조준선은 마우스를 따라다니고, 마우스를 움직이기 전에는 발판에 있다.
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
    const shake = this.missed < 0.3 ? 9 * Math.sin(this.missed * 60) * (1 - this.missed / 0.3) : 0;
    // 시연 커서가 갈 길. 이미 발판을 겨누고 있으면 제자리에서 클릭만 보여 준다.
    const aimed = this.reticle && this.onTarget;
    this.aimPath = { from: aimed ? to : { x: from.x + 10, y: from.y + 30 * zoom }, to };
    if (this.reticle) {
      const pulse = (this.clock * 1.2) % 1;
      this.lines.lineStyle(3, CYAN, 1 - pulse).strokeCircle(to.x, to.y, 12 + 22 * pulse);
    }
    const { x, y } = this.reticle ?? to;
    this.drawReticle(x + shake, y, Linear(48, 17, settle), this.onTarget ? 0xffffff : CYAN); // 발판을 겨누면 하얘진다
  }

  // 십자선에 원이 있는 조준선
  drawReticle(x, y, size, color) {
    for (const [width, tint] of [[6, 0x0e1f3e], [2.5, color]]) {
      this.lines.lineStyle(width, tint, 1).strokeCircle(x, y, size);
      for (const [dx, dy] of [[1, 0], [-1, 0], [0, 1], [0, -1]]) {
        const near = size * 0.4;
        const far = size * 1.6;
        this.lines.lineBetween(x + dx * near, y + dy * near, x + dx * far, y + dy * far);
      }
    }
    this.lines.fillStyle(color, 1).fillCircle(x, y, 2);
  }
}
