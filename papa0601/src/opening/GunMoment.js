import * as Phaser from 'phaser';
import { GunFx } from '../gravitygun/GunFx.js';
import { GunSprite, HAND_HEIGHT } from '../gravitygun/GunSprite.js';
import { PULL_COLOR as CYAN, drawReticle } from '../gravitygun/reticle.js';
import { playTone } from '../penrose/sound.js';
import { STEP } from '../physics.js';
import { EdgeBlur } from './EdgeBlur.js';
import {
  AIM_SLACK, BLUR_IN_TIME, BLUR_OUT_TIME, CATCH_DISTANCE, FIRE_TIME, GLIDE_GRAVITY, GLIDE_SHORT, GLIDE_SPEED, LINK_DELAY,
  LINK_TIME, MAGNET_RANGE, MAGNET_SPEED, PROMPT_DELAY, PULL_ARC, PULL_TIME, SLOW_IN_TIME, SLOW_SCALE,
} from './tuning.js';

// 중력건을 얻는 장면. 총의 실제 기능(GravityGun.js)이 아니라 한 번뿐인 연출이다.
//   floating(떠 있음, 가까이 가면 끌려옴) → offered(잡음, 슬로우, 점선과 커서 시연) → firing(빔이 뻗음) → pulling(끌려감) → done
// offered 동안 마우스로 조준하고, 발판 쪽을 향한 채 좌클릭을 누르고 있으면 끌려간다.
// 도착하기 전에 손을 떼면 offered로 돌아가 다시 느려진다. done부터는 GravityGun이 총을 맡는다.

const GLIDE_TURN = 0.12; // 날아가던 기세가 발판 쪽으로 휘는 정도(스텝마다, 0~1)
const GLIDE_FADE = 0.985; // 느려진 뒤 흘러가는 기세가 줄어드는 비율(스텝마다)
const NEARLY_THERE = 50; // 내려앉을 곳까지 옆으로 이만큼 남았으면 손을 떼도 도착한 것으로 친다(px)
const RETURN_SPEED = 90; // 놓친 총이 제자리로 돌아가는 빠르기(px/s)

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

// 자석: 총이 hand 쪽으로 끌려온다. 끌리는 정도(0~1)를 돌려주고, 범위 밖이면 0이다.
function attract(item, hand, dt) {
  const near = 1 - distanceBetween(item, hand) / MAGNET_RANGE;
  if (near <= 0) return 0;
  moveToward(item, hand, MAGNET_SPEED * (0.4 + 0.6 * near) * dt);
  return near;
}

export class GunMoment {
  // spot: 총이 떠 있는 곳 { angle, radius }, target: 끌려갈 발판
  constructor(scene, spot, target) {
    this.scene = scene;
    this.spot = spot;
    this.target = target;
    const edge = 1 / target.radius;
    this.anchor = { angle: target.start + 16 * edge, radius: target.radius - 5 }; // 빔이 닿는 곳
    this.landing = { angle: target.start + 60 * edge, radius: target.radius + 4 };
    this.hover = { angle: target.start - GLIDE_SHORT * edge, radius: target.radius - 10 }; // 총을 잡고 흘러가는 곳

    this.glow = scene.add.image(0, 0, 'glow').setTint(CYAN).setBlendMode(Phaser.BlendModes.ADD);
    this.lines = scene.add.graphics();
    this.item = scene.add.image(0, 0, 'gravity-item');
    this.fx = new GunFx(scene);
    this.sprite = new GunSprite(scene);
    scene.input.on('pointermove', () => (this.mouseMoved = true));
    scene.input.on('pointerdown', (pointer) => {
      if (!pointer.leftButtonDown()) return;
      this.mouseMoved = true;
      this.clicked = true;
      this.pressed = true;
    });
    this.edgeBlur = new EdgeBlur(scene);
    this.reset();
  }

  reset() {
    this.enter('floating');
    this.timeScale = 1;
    this.clock = 0;
    this.aimPath = null;
    this.place = { ...this.spot }; // 떠 있는 총의 지금 위치
    this.pulled = 0; // 주인공에게 끌려오는 정도(0~1)
    this.blur = 0; // 테두리 블러가 들어온 정도(0~1)
    this.edgeBlur.set(0);
    this.fx.reset();
  }

  enter(state) {
    this.state = state;
    this.time = 0; // 이 상태로 지난 실제 시간(초)
    this.clicked = false;
    this.pressed = false; // 이 상태에서 좌클릭을 새로 눌렀는지
    this.mouseMoved = false; // 마우스를 움직이기 전에는 발판을 겨눈 채로 둔다
    this.reticle = null; // 플레이어가 마우스로 겨눈 화면 위치
    this.missed = Infinity; // 빗나간 클릭 뒤로 지난 시간(초)
    this.scene.input.setDefaultCursor(state === 'floating' ? 'default' : 'none');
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

  // 궤적 미리보기용. 날아가는 동안의 몸 중심 위치를 차례로 주면, 총이 끌려와 잡히는 순간 true를 돌려준다.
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
      if (!this.holding) this.letGo(player);
      else if (this.time >= FIRE_TIME) this.bite(player);
    } else if (this.state === 'pulling') {
      if (this.holding) this.pull(player);
      else this.letGo(player);
    }
    return this.state === 'pulling';
  }

  get holding() {
    return this.scene.input.activePointer.leftButtonDown();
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
    player.glide = GLIDE_GRAVITY; // 날아가던 기세로 흘러간다
    player.setFlipX(false);
    playTone(this.scene, 'sine', 0.35, 520, 780, 0.07);
  }

  slow(player) {
    if (this.time < SLOW_IN_TIME) {
      this.glide(player);
    } else {
      player.speedAround *= GLIDE_FADE;
      player.fallSpeed *= GLIDE_FADE;
    }
    this.timeScale = Linear(1, SLOW_SCALE, Easing.Sine.InOut(Clamp(this.time / SLOW_IN_TIME, 0, 1)));
    if (!this.linked && this.time >= LINK_DELAY) playTone(this.scene, 'triangle', 0.12, 900, 1400, 0.05);
    this.linked = this.time >= LINK_DELAY;
  }

  // 감속하는 동안 기세를 발판 바로 앞(hover) 쪽으로 부드럽게 돌린다. 어떻게 날아왔든 조금만 당기면 닿는 곳에서 느려진다.
  glide(player) {
    const left = (SLOW_IN_TIME - this.time) * 0.5 + 0.05; // 다 느려질 때까지 흐를 게임 시간(초, 어림)
    const around = ((this.hover.angle - player.angleAround) * this.hover.radius) / left;
    const out = (this.hover.radius - player.radius) / left;
    const fit = Math.min(1, GLIDE_SPEED / (Math.hypot(around, out) || 1));
    player.speedAround = Linear(player.speedAround, around * fit, GLIDE_TURN);
    player.fallSpeed = Linear(player.fallSpeed, -out * fit, GLIDE_TURN);
  }

  fire() {
    this.enter('firing');
    playTone(this.scene, 'square', 0.12, 300, 900, 0.06);
  }

  // 빔이 닿는 순간 슬로우가 확 풀린다.
  bite(player) {
    this.enter('pulling');
    this.timeScale = 1;
    player.glide = null;
    this.from = { angle: player.angleAround, radius: player.radius };
    // 가다가 손을 뗐다면 남은 거리만큼만 걸린다.
    const whole = this.target.start - this.spot.angle;
    this.share = Clamp((this.landing.angle - player.angleAround) / whole, 0.35, 1);
    this.fx.burst('lock', () => this.anchor, true);
    this.scene.cameras.main.shake(140, 0.005);
    playTone(this.scene, 'triangle', PULL_TIME * this.share, 180, 720, 0.14);
  }

  pull(player) {
    const t = Clamp(this.time / (PULL_TIME * this.share), 0, 1);
    const along = Easing.Cubic.In(t) * 0.6 + t * 0.4; // 처음부터 확 당기고 점점 빨라진다
    const arc = PULL_ARC * this.share * Math.sin(Math.PI * along);
    player.angleAround = Linear(this.from.angle, this.landing.angle, along);
    player.radius = Linear(this.from.radius, this.landing.radius, along) + arc;
    player.grounded = false;
    player.fallSpeed = -300; // 솟는 자세
    if (t === 1) this.arrive(player);
  }

  arrive(player) {
    this.fx.burst('release', () => this.anchor, true);
    player.speedAround = 150;
    player.fallSpeed = 200;
    player.peak = player.radius;
    this.enter('done');
    this.scene.cameras.main.shake(160, 0.006);
    playTone(this.scene, 'sine', 0.22, 160, 50, 0.25);
  }

  // 도착하기 전에 손을 뗐다. 다시 느려지고, 누르고 있으라고 바로 시연한다.
  letGo(player) {
    const left = (this.landing.angle - player.angleAround) * this.landing.radius;
    if (left < NEARLY_THERE) {
      this.arrive(player);
      return;
    }
    this.enter('offered');
    this.time = LINK_DELAY + LINK_TIME + PROMPT_DELAY;
    this.linked = true;
    player.glide = GLIDE_GRAVITY;
    player.speedAround = 0;
    player.fallSpeed = -60;
    playTone(this.scene, 'sine', 0.2, 420, 260, 0.06);
  }

  draw(dt, player, zoom, project) {
    this.clock += dt;
    this.lines.clear();
    this.missed += dt;
    const floating = this.state === 'floating';
    this.item.setVisible(floating);
    this.glow.setVisible(floating || this.state === 'offered');
    const aiming = this.busy && player.alive; // 그 뒤의 총은 GravityGun이 그린다
    this.sprite.setVisible(aiming);
    this.link = null; // 이번 프레임에 그릴 빔
    if (floating) this.drawItem(zoom, project);
    else if (aiming) this.drawGun(player, zoom, project);
    this.fx.draw(dt, this.link, zoom, project);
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
    this.item.setPosition(x, y).setRotation(lean).setScale(zoom * (0.62 + 0.08 * pulled));
    this.glow.setPosition(x, y).setDisplaySize(size, size).setAlpha(0.75 + 0.25 * pulled);
  }

  drawGun(player, zoom, project) {
    const hand = project(player.angleAround, player.radius + HAND_HEIGHT);
    const anchor = project(this.anchor.angle, this.anchor.radius);
    this.glow.setPosition(hand.x, hand.y).setDisplaySize(190 * zoom, 190 * zoom).setAlpha(0.5);
    const aim = this.state === 'offered' ? this.takeAim(hand, project) : angleTo(hand, anchor);
    const muzzle = this.sprite.aim(hand, zoom, aim);
    this.sprite.setActive(this.state !== 'offered');
    if (this.state === 'offered') {
      this.drawLink(muzzle, anchor, zoom);
      return;
    }
    const reach = this.state === 'firing' ? Clamp(this.time / FIRE_TIME, 0, 1) : 1;
    const tip = { x: Linear(muzzle.x, anchor.x, reach), y: Linear(muzzle.y, anchor.y, reach) };
    this.link = { from: muzzle, to: tip, pull: true, held: reach === 1 };
  }

  // 총을 겨눌 화면 각도. 발판을 겨눈 채 좌클릭을 누르고 있으면 여기서 발사한다.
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
    if (ready && this.pressed && this.holding && this.onTarget) this.fire();
    else if (ready && this.clicked && !this.onTarget) this.miss();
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
    // 시연 커서가 갈 길. 이미 발판을 겨누고 있으면 제자리에서 누르는 것만 보여 준다.
    const aimed = this.reticle && this.onTarget;
    this.aimPath = { from: aimed ? to : { x: from.x + 10, y: from.y + 30 * zoom }, to };
    if (this.reticle) {
      const pulse = (this.clock * 1.2) % 1;
      this.lines.lineStyle(3, CYAN, 1 - pulse).strokeCircle(to.x, to.y, 12 + 22 * pulse);
    }
    const { x, y } = this.reticle ?? to;
    drawReticle(this.lines, x + shake, y, Linear(48, 17, settle), this.onTarget ? 0xffffff : CYAN); // 발판을 겨누면 하얘진다
  }
}
