import * as Phaser from 'phaser';
import { speedToReach } from './gravity.js';
import { BODY_WIDTH, STEP } from './physics.js';
import { ESCAPE_RADIUS, PLATFORMS, isOver } from './rings.js';

// 잔해를 던져 튀어 오르는 부스터. 키는 하나이고, 있는 곳에 따라 물리가 바뀐다.
// - 에르고스피어 안: 펜로즈 부스트. 높은 데서 떨어져 블랙홀에 바짝 붙어 누를수록 크게 튄다. 늦으면 삼켜진다.
// - 에르고스피어 밖: 운동량 보존. 잔해를 아래로 민 반동으로 떠오른다. 무거울수록 멀리 간다.
export const ERGO_RADIUS = 450; // 에르고스피어 바깥 경계(px). 몸 중심이 이 안이면 펜로즈 모드

// 펜로즈 세기 = 떨어진 높이 × 누른 순간 블랙홀과의 가까움. 정답 거리는 없고, 버틸수록 이득이다.
const FULL_DROP = 520; // 이만큼 떨어지면 높이 쪽은 최대(px). 꼭대기에서 점프해 뛰어내리는 정도
const CLOSENESS_CURVE = 1.5; // 클수록 마지막 순간까지 버텨야 이득이 커진다
// 튀어 오르는 정점의 목표, 블랙홀 중심에서의 거리(px). 물리 스텝 오차로 실제 정점은 조금 낮다.
const WEAK_REACH = 460;
const FULL_REACH = 1340; // 탈출선을 넘는다. 제대로 건 도박은 한 방에 탈출할 수 있다.
const DANGER_GAP = 45; // 블랙홀 표면이 이만큼 가까우면 위험 신호가 번쩍인다(px)

const PUSH_SPEED = 400; // 무게 1인 잔해를 밀었을 때의 반동(px/s)
const LIGHT = { weight: 1, width: 13, height: 11, color: 0xd9ccff, glow: 64 };
const HEAVY = { weight: 1.6, width: 23, height: 20, color: 0x9c8fd0, glow: 96 };

// 잔해를 들고 틈으로 다이빙하면, 삼켜지기 직전에만 시간이 부드럽게 느려진다.
// 가장 느릴 때 화면상 CRAWL_SPEED로 다가가도록 맞춰서, 높은 데서 빠르게 떨어져도 고민할 시간은 비슷하다.
const SLOW_GAP = 70; // 블랙홀 표면까지 이만큼 남았을 때부터 느려진다(px). 확 느껴지는 건 40px쯤부터
const SLOWEST_GAP = 4; // 여기서 가장 느리다(px)
const CRAWL_SPEED = 35; // 작을수록 더 느려진다(px/s)
const RELEASE_STEPS = 10; // 쏜 뒤 원래 속도로 풀리는 길이(물리 스텝, 60 = 1초)

const PREVIEW_STEPS = 200; // 궤적을 미리 보는 길이(물리 스텝, 60 = 1초)
const DOT_GAP = 17; // 점선 간격(px)

const HOVER = 28; // 고리 위로 떠 있는 높이
const CARRY_SIDE = 30; // 든 잔해가 몸 왼쪽으로 떨어진 거리
const PICKUP_DISTANCE = 32;
const RETURN_TIME = 4; // 쓴 잔해가 제자리에 다시 나타나기까지
const TRAIL_SPEED = 350; // 이보다 빠르게 솟는 동안 빛 꼬리를 남긴다

const ERGO_LIGHT = 0xa98bff;
const PUSH_COLOR = 0xa9d4ff;
const ESCAPE_COLOR = 0xffe08a; // 이대로 쏘면 탈출한다

const { Clamp, Linear, SmoothStep } = Phaser.Math;
const { KeyCodes } = Phaser.Input.Keyboard;

export class Booster {
  // spots: 잔해를 둘 곳 [{ angle(rad), radius(고리 윗면, px), heavy }]
  constructor(scene, world, holeSize, spots) {
    this.holeSize = holeSize;
    this.debris = spots.map(({ angle, radius, heavy }) => {
      const kind = heavy ? HEAVY : LIGHT;
      const glow = scene.add.image(0, 0, 'glow').setTint(ERGO_LIGHT).setBlendMode(Phaser.BlendModes.ADD);
      const chunk = scene.add.rectangle(0, 0, kind.width, kind.height, kind.color);
      world.add([glow, chunk]);
      return { kind, home: { angle, radius: radius + HOVER }, glow, chunk };
    });
    this.sparks = scene.add.particles(0, 0, 'glow', {
      emitting: false,
      lifespan: { min: 250, max: 600 },
      speed: { min: 30, max: 260 },
      scale: { start: 0.16, end: 0 },
      tint: [0xffffff, LIGHT.color, ERGO_LIGHT],
      blendMode: Phaser.BlendModes.ADD,
    });
    world.add(this.sparks);
    this.hud = scene.add.graphics();

    for (const code of [KeyCodes.X, KeyCodes.J]) {
      scene.input.keyboard.addKey(code).setEmitOnRepeat(false).on('down', () => (this.pressed = true));
    }
    this.reset();
  }

  reset() {
    this.held = null;
    this.time = 0;
    this.pressed = false;
    this.trailing = false;
    this.preview = null;
    this.timeScale = 1; // 지금 게임 시간의 빠르기
    this.slowedTo = 1; // 마지막 다이빙에서 느려진 정도
    this.released = 0; // 슬로우가 풀리기 시작하고 지난 스텝
    this.debris.forEach((item) => this.float(item));
  }

  float(item) {
    Object.assign(item, { state: 'floating', angle: item.home.angle, radius: item.home.radius, speed: 0 });
  }

  // 지금 키를 누르면 쓰게 될 모드: 'penrose', 'push', 또는 잔해가 없으면 null
  mode(player) {
    if (!this.held || !player.alive) return null;
    return player.centerRadius <= ERGO_RADIUS ? 'penrose' : 'push';
  }

  // 블랙홀과의 가까움. 0(에르고스피어 가장자리) ~ 1(블랙홀 표면). 펜로즈 모드가 아니면 0
  closeness(player) {
    if (this.mode(player) !== 'penrose') return 0;
    return Clamp((ERGO_RADIUS - player.centerRadius) / (ERGO_RADIUS - this.holeSize), 0, 1);
  }

  // 지금 누르면 나올 펜로즈 부스트의 세기(0~1)
  power(player) {
    return Clamp(player.drop / FULL_DROP, 0, 1) * this.closeness(player) ** CLOSENESS_CURVE;
  }

  // 잔해와 띠가 달아오르는 정도(0~1). 높은 데서 떨어질수록 더 뜨겁다.
  heat(player) {
    return this.closeness(player) * (0.55 + 0.45 * Clamp(player.drop / FULL_DROP, 0, 1));
  }

  // 삼켜지기 직전의 위험 신호(0~1)
  danger(player) {
    if (this.mode(player) !== 'penrose' || player.fallSpeed <= 0) return 0;
    return Clamp(1 - (player.centerRadius - this.holeSize) / DANGER_GAP, 0, 1);
  }

  // 블랙홀까지 막는 발판 없이 떨어지는 중인지
  inShaft(player) {
    if (player.grounded || player.fallSpeed <= 0) return false;
    return !PLATFORMS.some(
      (platform) => platform.radius <= player.radius && isOver(platform, player.angleAround, BODY_WIDTH / 2),
    );
  }

  updateTimeScale(player) {
    if (this.mode(player) === 'penrose' && this.inShaft(player)) {
      const gap = player.centerRadius - this.holeSize;
      const slowest = Math.min(1, CRAWL_SPEED / player.fallSpeed);
      this.timeScale = Linear(1, slowest, 1 - SmoothStep(gap, SLOWEST_GAP, SLOW_GAP));
      this.slowedTo = this.timeScale;
      this.released = 0;
    } else {
      this.released += 1;
      this.timeScale = this.releaseScale(this.released);
    }
  }

  // 슬로우가 풀리기 시작하고 steps 스텝 뒤의 시간 빠르기
  releaseScale(steps) {
    return Linear(this.slowedTo, 1, SmoothStep(steps, 0, RELEASE_STEPS));
  }

  // 키를 썼으면 { kind: 'penrose' | 'push', power: 연출 세기 0~1, apex: 펜로즈일 때 정점 }, 아니면 null을 돌려준다.
  step(dt, player) {
    this.time += dt;
    this.debris.forEach((item) => this.stepDebris(item, dt, player));
    player.diving = this.held !== null;

    this.trailing &&= player.alive && player.fallSpeed < -TRAIL_SPEED;
    if (this.trailing) this.emitAt(player.angleAround, player.centerRadius, 1);

    const mode = this.pressed ? this.mode(player) : null;
    this.pressed = false;
    if (!mode) return null;

    const result = mode === 'penrose' ? this.penrose(player) : this.push(player);
    this.trailing = true;
    this.emitAt(player.angleAround, player.radius, Math.round(6 + 28 * result.power));
    this.drop();
    return result;
  }

  // 지금 펜로즈 부스트를 쓰면 튀어 나갈 속도(px/s)
  penroseSpeed(player) {
    const from = player.centerRadius;
    const reach = Math.max(Linear(WEAK_REACH, FULL_REACH, this.power(player)), from + 40);
    return speedToReach(this.holeSize, from, reach);
  }

  penrose(player) {
    const power = Math.sqrt(this.power(player)); // 약한 부스트도 손맛은 나게
    const { apex } = this.predict(player);
    player.launch(this.penroseSpeed(player));
    return { kind: 'penrose', power, apex };
  }

  // 다이빙 중에 "지금 누르면 이렇게 날아간다"를 미리 계산한다.
  updatePreview(player) {
    const diving = this.mode(player) === 'penrose' && !player.grounded && player.fallSpeed > 0;
    this.preview = diving ? this.predict(player) : null;
  }

  predict(player) {
    const dtAt = (step) => STEP * this.releaseScale(this.released + step);
    return player.predictLaunch(this.penroseSpeed(player), dtAt, this.holeSize, ESCAPE_RADIUS, PREVIEW_STEPS);
  }

  // 솟는 중이면 에너지를 더한다. 그래서 언제 눌러도 닿는 높이가 거의 같다.
  push(player) {
    const rising = Math.max(-player.fallSpeed, 0);
    const { weight } = this.held.kind;
    player.launch(Math.hypot(rising, PUSH_SPEED * weight));
    return { kind: 'push', power: 0.2 * weight };
  }

  stepDebris(item, dt, player) {
    if (item.state === 'floating') {
      const dx = Math.sin((player.angleAround - item.angle) / 2) * 2 * item.radius;
      const near = Math.hypot(dx, player.centerRadius - item.radius) <= PICKUP_DISTANCE;
      if (near && !this.held && player.alive) {
        item.state = 'held';
        this.held = item;
      }
    }
    if (item.state === 'held') {
      item.radius = player.centerRadius;
      item.angle = player.angleAround - CARRY_SIDE / item.radius;
    } else if (item.state === 'falling') {
      item.speed += 5000 * dt;
      item.radius -= item.speed * dt;
      if (item.radius < this.holeSize - 60) {
        item.state = 'gone';
        item.returnIn = RETURN_TIME;
      }
    } else if (item.state === 'gone') {
      item.returnIn -= dt;
      if (item.returnIn <= 0) this.float(item);
    }
  }

  // 든 잔해를 블랙홀로 떨어뜨린다.
  drop() {
    if (!this.held) return;
    this.held.state = 'falling';
    this.held.speed = 300;
    this.held = null;
  }

  emitAt(angle, radius, count) {
    this.sparks.emitParticleAt(Math.sin(angle) * radius, -Math.cos(angle) * radius, count);
  }

  // project(angle, radius): 블랙홀 기준 위치를 화면 위치 { x, y, lean }로 바꾸는 함수
  draw(player, zoom, project) {
    const playerHeat = this.heat(player);
    for (const item of this.debris) {
      const bob = item.state === 'floating' ? Math.sin(this.time * 2.4 + item.home.angle * 5) * 4 : 0;
      const radius = item.radius + bob;
      const x = Math.sin(item.angle) * radius;
      const y = -Math.cos(item.angle) * radius;
      const alpha = item.state === 'gone' ? 0 : Clamp((radius - this.holeSize + 60) / 60, 0, 1);
      const spin = { floating: 1.1, held: 0, falling: 9, gone: 0 }[item.state];
      const heat = item.state === 'held' ? playerHeat : 0; // 블랙홀에 가까울수록 달아오른다
      const size = item.kind.glow * (1 + 2 * heat);
      item.chunk.setPosition(x, y).setRotation(item.angle + this.time * spin).setAlpha(alpha);
      item.glow.setPosition(x, y).setDisplaySize(size, size).setAlpha((0.6 + 0.4 * heat) * alpha);
    }

    this.hud.clear();
    if (this.preview) this.drawPreview(player, zoom, project);
    if (this.mode(player) === 'push') this.drawArrow(zoom, project);
  }

  // 점선 궤적. 점은 날아갈 방향으로 흐르고, 세게 튈수록 밝고 굵다.
  drawPreview(player, zoom, project) {
    const { points, end } = this.preview;
    const heat = this.heat(player);
    const color = end === 'escape' ? ESCAPE_COLOR : heat > 0.6 ? 0xffffff : LIGHT.color;
    const flow = (this.time * 150) % DOT_GAP;
    let untilDot = DOT_GAP + flow;
    let before = { angle: player.angleAround, radius: player.centerRadius };

    for (const point of points) {
      const across = (point.angle - before.angle) * point.radius;
      const length = Math.hypot(across, point.radius - before.radius);
      while (untilDot <= length) {
        const t = untilDot / length;
        const dot = project(Linear(before.angle, point.angle, t), Linear(before.radius, point.radius, t));
        this.hud.fillStyle(color, (point.rising ? 1 : 0.4) * (0.55 + 0.45 * heat));
        this.hud.fillCircle(dot.x, dot.y, (point.rising ? 2.2 + 1.8 * heat : 2) * zoom);
        untilDot += DOT_GAP;
      }
      untilDot -= length;
      before = point;
    }

    // 도착하는 곳: 발판에 내려앉거나 탈출선을 넘는 자리
    if (end !== 'land' && end !== 'escape') return;
    const spot = project(before.angle, before.radius);
    const size = (13 + 2 * Math.sin(this.time * 12)) * zoom;
    this.hud.lineStyle(2.5, color, 0.95);
    this.hud.strokeCircle(spot.x, spot.y, size);
    this.hud.fillStyle(color, 0.35);
    this.hud.fillCircle(spot.x, spot.y, size * 0.6);
  }

  // 밀기 모드: 든 잔해 아래에 블랙홀 쪽을 가리키는 화살표. 무거우면 두 개.
  drawArrow(zoom, project) {
    const { angle, radius, kind } = this.held;
    const bounce = 2 * Math.sin(this.time * 7);
    const count = kind === HEAVY ? 2 : 1;
    this.hud.fillStyle(PUSH_COLOR, 0.95);
    for (let i = 0; i < count; i++) {
      const top = radius - kind.height / 2 - 7 - 11 * i + bounce;
      const left = project(angle - 9 / radius, top);
      const right = project(angle + 9 / radius, top);
      const tip = project(angle, top - 10);
      this.hud.fillTriangle(left.x, left.y, right.x, right.y, tip.x, tip.y);
    }
  }
}
