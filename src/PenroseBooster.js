import * as Phaser from 'phaser';
import { speedToReach } from './gravity.js';

// 펜로즈 부스터: 잔해를 들고 블랙홀로 빠져들다가, 닿기 직전에 잔해를 던지고 퐁 튀어 나온다.
// 블랙홀에 가까울 때 누를수록 크게 튄다.
export const ERGO_RADIUS = 450; // 에르고스피어 바깥 경계(px). 몸 중심이 이 안에 있어야 쓸 수 있다.

// 블랙홀 표면과 몸 중심 사이의 거리(px)에 따른 세기
const WEAK_GAP = 106; // 안쪽 고리 위에 서 있을 때. 여기서 누르면 살짝만 튄다.
const BEST_GAP = 22; // 이만큼 가까우면 최대
// 튀어 오르는 높이의 목표: 블랙홀 중심에서 정점까지(px). 물리 스텝 오차로 실제 정점은 이보다 조금 낮다.
const WEAK_REACH = 480;
const BEST_REACH = 890; // 실제로는 가장 바깥 고리 바로 위. 탈출선은 넘지 않는다.

const SLOWEST = 0.45; // 잔해를 들고 떨어질 때, 블랙홀 코앞에서 시간이 느려지는 정도(1이면 안 느려짐)

const HOVER = 28; // 고리 위로 떠 있는 높이
const CARRY_HEIGHT = 32; // 든 잔해가 몸 중심 위로 떠 있는 높이
const PICKUP_DISTANCE = 32;
const RETURN_TIME = 4; // 쓴 잔해가 제자리에 다시 나타나기까지
const TRAIL_SPEED = 350; // 이보다 빠르게 솟는 동안 빛 꼬리를 남긴다

const DEBRIS_COLOR = 0xd9ccff;
const ERGO_LIGHT = 0xa98bff;
const { KeyCodes } = Phaser.Input.Keyboard;

export class PenroseBooster {
  // spots: 잔해를 둘 곳 [{ angle(rad), radius(고리 윗면, px) }]
  constructor(scene, world, holeSize, spots) {
    this.scene = scene;
    this.holeSize = holeSize;
    this.debris = spots.map(({ angle, radius }) => {
      const glow = scene.add.image(0, 0, 'glow').setTint(ERGO_LIGHT).setBlendMode(Phaser.BlendModes.ADD);
      const chunk = scene.add.rectangle(0, 0, 15, 13, DEBRIS_COLOR);
      world.add([glow, chunk]);
      return { home: { angle, radius: radius + HOVER }, glow, chunk };
    });
    this.sparks = scene.add.particles(0, 0, 'glow', {
      emitting: false,
      lifespan: { min: 250, max: 600 },
      speed: { min: 30, max: 260 },
      scale: { start: 0.16, end: 0 },
      tint: [0xffffff, DEBRIS_COLOR, ERGO_LIGHT],
      blendMode: Phaser.BlendModes.ADD,
    });
    world.add(this.sparks);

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

  // 잔해를 들고 에르고스피어 안에 있는지
  isReady(player) {
    return this.held !== null && player.alive && player.centerRadius <= ERGO_RADIUS;
  }

  // 지금 누르면 나오는 세기. 0(약함) ~ 1(블랙홀 코앞)
  power(player) {
    if (!this.isReady(player)) return 0;
    const gap = player.centerRadius - this.holeSize;
    return Phaser.Math.Clamp((WEAK_GAP - gap) / (WEAK_GAP - BEST_GAP), 0, 1);
  }

  // 블랙홀 가까이에서는 시간이 느리게 흐른다. 누를 순간을 잡을 틈을 준다.
  timeScale(player) {
    return player.fallSpeed > 0 ? Phaser.Math.Linear(1, SLOWEST, this.power(player)) : 1;
  }

  // 튀어 나갔으면 세기(0~1)를, 아니면 null을 돌려준다.
  step(dt, player) {
    this.time += dt;
    this.debris.forEach((item) => this.stepDebris(item, dt, player));

    this.trailing &&= player.alive && player.fallSpeed < -TRAIL_SPEED;
    if (this.trailing) this.emitAt(player.angleAround, player.centerRadius, 1);

    const fire = this.pressed && this.isReady(player);
    this.pressed = false;
    if (!fire) return null;

    const power = this.power(player);
    const from = player.centerRadius;
    const reach = Math.max(Phaser.Math.Linear(WEAK_REACH, BEST_REACH, power ** 1.4), from + 40);
    player.launch(speedToReach(this.holeSize, from, reach));
    this.trailing = true;
    this.held.radius = player.radius; // 발밑으로 차 내듯 던진다
    this.drop();
    this.emitAt(player.angleAround, player.radius, Math.round(8 + 26 * power));
    return power;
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
      item.angle = player.angleAround;
      item.radius = player.centerRadius + CARRY_HEIGHT;
    } else if (item.state === 'falling') {
      item.speed += 5000 * dt;
      item.radius -= item.speed * dt;
      item.angle -= 1.2 * dt;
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
    this.held.speed = 200;
    this.held = null;
  }

  emitAt(angle, radius, count) {
    this.sparks.emitParticleAt(Math.sin(angle) * radius, -Math.cos(angle) * radius, count);
  }

  draw(player) {
    const power = this.power(player);
    for (const item of this.debris) {
      const held = item.state === 'held';
      const bob = item.state === 'floating' ? Math.sin(this.time * 2.4 + item.home.angle * 5) * 4 : 0;
      const radius = item.radius + bob;
      const x = Math.sin(item.angle) * radius;
      const y = -Math.cos(item.angle) * radius;
      const alpha = item.state === 'gone' ? 0 : Phaser.Math.Clamp((radius - this.holeSize + 60) / 60, 0, 1);
      const spin = item.state === 'falling' ? 9 : 1.1;
      // 든 잔해는 블랙홀에 가까워질수록 크게 달아오른다.
      const heat = held ? power : 0;
      item.chunk.setPosition(x, y).setRotation(item.angle + this.time * spin).setScale(1 + 0.35 * heat).setAlpha(alpha);
      item.glow.setPosition(x, y).setDisplaySize(70 + 110 * heat, 70 + 110 * heat).setAlpha((0.6 + 0.4 * heat) * alpha);
    }
  }
}
