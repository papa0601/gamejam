import * as Phaser from 'phaser';
import { speedToReach } from './gravity.js';

// 잔해를 던져 튀어 오르는 부스터. 키는 하나이고, 있는 곳에 따라 물리가 바뀐다.
// - 에르고스피어 안: 펜로즈 부스트. 적당히 떨어졌을 때 누르면 블랙홀이 힘을 보태 크게 튄다.
// - 에르고스피어 밖: 운동량 보존. 잔해를 아래로 민 반동으로 떠오른다. 무거울수록 멀리 간다.
export const ERGO_RADIUS = 450; // 에르고스피어 바깥 경계(px). 몸 중심이 이 안이면 펜로즈 모드

// 펜로즈 타이밍: 떨어지기 시작한 곳에서 내려온 거리(px). 어디서 떨어지든 기준이 같다.
const GOOD_FROM = 55; // 이보다 일찍 누르면 약하다
const GOOD_TO = 110; // 이보다 많이 떨어지면 속도가 너무 붙어 부스트가 상쇄된다
const GAUGE_MAX = 150;

// 펜로즈 세기: 튀어 오르는 정점의 목표, 블랙홀 중심에서의 거리(px). 물리 스텝 오차로 실제 정점은 조금 낮다.
const WEAK_REACH = 480; // 너무 일찍 눌렀을 때
const FAR_REACH = 620; // 타이밍은 맞지만 에르고스피어 가장자리
const NEAR_REACH = 890; // 타이밍도 맞고 블랙홀 코앞. 가장 바깥 고리 바로 위까지
const CANCELED_SPEED = 90; // 상쇄됐을 때 남는 속도(px/s)

const PUSH_SPEED = 400; // 무게 1인 잔해를 밀었을 때의 반동(px/s)
const LIGHT = { weight: 1, width: 13, height: 11, color: 0xd9ccff, glow: 64 };
const HEAVY = { weight: 1.6, width: 23, height: 20, color: 0x9c8fd0, glow: 96 };

const SLOWEST = 0.45; // 펜로즈 타이밍 구간에서 시간이 느려지는 정도(1이면 안 느려짐)

const HOVER = 28; // 고리 위로 떠 있는 높이
const CARRY_SIDE = 30; // 든 잔해가 몸 왼쪽으로 떨어진 거리
const PICKUP_DISTANCE = 32;
const RETURN_TIME = 4; // 쓴 잔해가 제자리에 다시 나타나기까지
const TRAIL_SPEED = 350; // 이보다 빠르게 솟는 동안 빛 꼬리를 남긴다

const ERGO_LIGHT = 0xa98bff;
const GOOD_COLOR = 0x7dffb0;
const FAIL_COLOR = 0xff5a5a;
const PUSH_COLOR = 0xa9d4ff;

const { Clamp, Linear, DegToRad } = Phaser.Math;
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

  // 펜로즈 타이밍. quality: 0(너무 이름) ~ 1(딱 좋음), closeness: 0(가장자리) ~ 1(블랙홀 표면)
  judge(player) {
    return {
      canceled: player.drop > GOOD_TO,
      quality: Clamp(player.drop / GOOD_FROM, 0, 1) ** 1.5,
      closeness: Clamp((ERGO_RADIUS - player.centerRadius) / (ERGO_RADIUS - this.holeSize), 0, 1),
    };
  }

  // 지금 누르면 나올 펜로즈 부스트의 세기(0~1). 빛과 연출의 강도에 쓴다.
  power(player) {
    if (this.mode(player) !== 'penrose') return 0;
    const { canceled, quality, closeness } = this.judge(player);
    return canceled ? 0 : quality * (0.4 + 0.6 * closeness);
  }

  timeScale(player) {
    if (this.mode(player) !== 'penrose' || player.fallSpeed <= 0) return 1;
    const { canceled, quality } = this.judge(player);
    return canceled ? 1 : Linear(1, SLOWEST, quality);
  }

  // 키를 썼으면 { kind: 'penrose' | 'canceled' | 'push', power: 0~1 }, 아니면 null을 돌려준다.
  step(dt, player) {
    this.time += dt;
    this.debris.forEach((item) => this.stepDebris(item, dt, player));

    this.trailing &&= player.alive && player.fallSpeed < -TRAIL_SPEED;
    if (this.trailing) this.emitAt(player.angleAround, player.centerRadius, 1);

    const mode = this.pressed ? this.mode(player) : null;
    this.pressed = false;
    if (!mode) return null;

    const result = mode === 'penrose' ? this.penrose(player) : this.push(player);
    this.trailing = result.kind !== 'canceled';
    this.emitAt(player.angleAround, player.radius, Math.round(6 + 28 * result.power));
    this.drop();
    return result;
  }

  penrose(player) {
    const { canceled, quality, closeness } = this.judge(player);
    const power = this.power(player);
    if (canceled) {
      player.launch(CANCELED_SPEED);
      return { kind: 'canceled', power: 0 };
    }
    const from = player.centerRadius;
    const reach = Linear(WEAK_REACH, Linear(FAR_REACH, NEAR_REACH, closeness), quality);
    player.launch(speedToReach(this.holeSize, from, Math.max(reach, from + 40)));
    return { kind: 'penrose', power };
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
    const power = this.power(player);
    for (const item of this.debris) {
      const bob = item.state === 'floating' ? Math.sin(this.time * 2.4 + item.home.angle * 5) * 4 : 0;
      const radius = item.radius + bob;
      const x = Math.sin(item.angle) * radius;
      const y = -Math.cos(item.angle) * radius;
      const alpha = item.state === 'gone' ? 0 : Clamp((radius - this.holeSize + 60) / 60, 0, 1);
      const spin = { floating: 1.1, held: 0, falling: 9, gone: 0 }[item.state];
      const heat = item.state === 'held' ? power : 0; // 펜로즈 준비가 될수록 달아오른다
      const size = item.kind.glow * (1 + 1.4 * heat);
      item.chunk.setPosition(x, y).setRotation(item.angle + this.time * spin).setAlpha(alpha);
      item.glow.setPosition(x, y).setDisplaySize(size, size).setAlpha((0.6 + 0.4 * heat) * alpha);
    }

    this.hud.clear();
    const mode = this.mode(player);
    if (mode === 'penrose') this.drawGauge(player, zoom);
    if (mode === 'push') this.drawArrow(zoom, project);
  }

  // 낙하 게이지: 몸 오른쪽에서 위에서 아래로 차오른다.
  drawGauge(player, zoom) {
    const at = (drop) => player.rotation + DegToRad(Linear(-52, 52, Clamp(drop / GAUGE_MAX, 0, 1)));
    const arc = (from, to, width, color, alpha) => {
      this.hud.lineStyle(width * zoom, color, alpha);
      this.hud.beginPath();
      this.hud.arc(player.x, player.y, 36 * zoom, at(from), at(to));
      this.hud.strokePath();
    };
    arc(0, GOOD_FROM, 4, 0xffffff, 0.22);
    arc(GOOD_FROM, GOOD_TO, 4, GOOD_COLOR, 0.45);
    arc(GOOD_TO, GAUGE_MAX, 4, FAIL_COLOR, 0.4);

    const { drop } = player;
    if (drop < 1) return;
    const color = drop > GOOD_TO ? FAIL_COLOR : drop >= GOOD_FROM ? GOOD_COLOR : 0xffffff;
    arc(0, drop, 7, color, 1);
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
