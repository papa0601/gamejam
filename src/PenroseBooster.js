import * as Phaser from 'phaser';

// 펜로즈 부스터: 에르고스피어 안에서 잔해를 블랙홀에 던지고 그 반동으로 튀어 나간다.
export const ERGO_RADIUS = 450; // 에르고스피어 바깥 경계(px). 몸 중심이 이 안에 있어야 쓸 수 있다.

const BOOST_SPEED = 1060; // 타이밍이 맞았을 때. 안쪽 고리에서 다섯째 고리 위까지 닿는다.
const MISS_SPEED = 500; // 빗나갔을 때의 작은 점프

// 타이밍 원: BEAT초에 몸에 겹치고, CYCLE초마다 다시 시작한다.
const CYCLE = 1.2;
const BEAT = 1.0;
const WINDOW = 0.08; // 앞뒤로 봐주는 시간(초)
const RING_FROM = 110;
const RING_BODY = 27; // 몸을 감싸는 원

const HOVER = 28; // 고리 위로 떠 있는 높이
const CARRY_HEIGHT = 32; // 든 잔해가 몸 중심 위로 떠 있는 높이
const PICKUP_DISTANCE = 32;
const RETURN_TIME = 4; // 쓴 잔해가 제자리에 다시 나타나기까지

const DEBRIS_COLOR = 0xd9ccff;
const ERGO_LIGHT = 0xa98bff;
const { KeyCodes } = Phaser.Input.Keyboard;

export class PenroseBooster {
  // spots: 잔해를 둘 곳 [{ angle(rad), radius(고리 윗면, px) }]
  constructor(scene, world, spots) {
    this.scene = scene;
    this.debris = spots.map(({ angle, radius }) => {
      const glow = scene.add.image(0, 0, 'glow').setDisplaySize(70, 70).setTint(ERGO_LIGHT);
      glow.setBlendMode(Phaser.BlendModes.ADD);
      const chunk = scene.add.rectangle(0, 0, 15, 13, DEBRIS_COLOR);
      world.add([glow, chunk]);
      return { home: { angle, radius: radius + HOVER }, glow, chunk };
    });
    this.ring = scene.add.graphics().setBlendMode(Phaser.BlendModes.ADD);

    for (const code of [KeyCodes.X, KeyCodes.J]) {
      scene.input.keyboard.addKey(code).setEmitOnRepeat(false).on('down', () => (this.pressed = true));
    }
    this.reset();
  }

  reset() {
    this.held = null;
    this.clock = 0;
    this.time = 0;
    this.pressed = false;
    this.burst = null;
    this.debris.forEach((item) => this.float(item));
  }

  float(item) {
    Object.assign(item, { state: 'floating', angle: item.home.angle, radius: item.home.radius, speed: 0 });
  }

  // 잔해를 들고 에르고스피어 안에 있는지
  isReady(player) {
    return this.held !== null && player.alive && player.centerRadius <= ERGO_RADIUS;
  }

  // 부스트했으면 'boost' 또는 'miss'를 돌려준다.
  step(dt, player, holeSize) {
    // 판정은 시계를 넘기기 전에, 누른 순간 화면에 보이던 원을 기준으로 한다.
    const onBeat = Math.abs(this.clock - BEAT) <= WINDOW;
    this.time += dt;
    this.clock = (this.clock + dt) % CYCLE;
    if (this.burst && (this.burst.age += dt) > 0.4) this.burst = null;

    this.debris.forEach((item) => this.stepDebris(item, dt, player, holeSize));

    const fire = this.pressed && this.isReady(player);
    this.pressed = false;
    if (!fire) return null;

    player.launch(onBeat ? BOOST_SPEED : MISS_SPEED);
    this.drop();
    if (onBeat) this.burst = { age: 0 };
    return onBeat ? 'boost' : 'miss';
  }

  stepDebris(item, dt, player, holeSize) {
    if (item.state === 'floating') {
      const dx = Math.sin((player.angleAround - item.angle) / 2) * 2 * item.radius;
      const near = Math.hypot(dx, player.centerRadius - item.radius) <= PICKUP_DISTANCE;
      if (near && !this.held && player.alive) {
        item.state = 'held';
        this.held = item;
        this.clock = 0;
      }
    }
    if (item.state === 'held') {
      item.angle = player.angleAround;
      item.radius = player.centerRadius + CARRY_HEIGHT;
    } else if (item.state === 'falling') {
      item.speed += 5000 * dt;
      item.radius -= item.speed * dt;
      item.angle -= 1.2 * dt;
      if (item.radius < holeSize - 60) {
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

  draw(player, zoom, holeSize) {
    for (const item of this.debris) {
      const bob = item.state === 'floating' ? Math.sin(this.time * 2.4 + item.home.angle * 5) * 4 : 0;
      const radius = item.radius + bob;
      const x = Math.sin(item.angle) * radius;
      const y = -Math.cos(item.angle) * radius;
      const alpha = item.state === 'gone' ? 0 : Phaser.Math.Clamp((radius - holeSize + 60) / 60, 0, 1);
      const spin = item.state === 'falling' ? 9 : 1.1;
      item.chunk.setPosition(x, y).setRotation(item.angle + this.time * spin).setAlpha(alpha);
      item.glow.setPosition(x, y).setAlpha(0.6 * alpha);
    }

    const { ring } = this;
    ring.clear();
    if (this.isReady(player)) {
      const onBeat = Math.abs(this.clock - BEAT) <= WINDOW;
      const progress = Math.min(this.clock / BEAT, 1);
      const late = Math.max(this.clock - BEAT, 0) / (CYCLE - BEAT);
      const radius = Phaser.Math.Linear(RING_FROM, RING_BODY, progress) - 12 * late;

      ring.lineStyle(onBeat ? 4 : 1.5, onBeat ? 0xffffff : ERGO_LIGHT, onBeat ? 1 : 0.6);
      ring.strokeCircle(player.x, player.y, RING_BODY * zoom);
      ring.lineStyle(3, onBeat ? 0xffffff : DEBRIS_COLOR, (0.25 + 0.75 * progress) * (1 - late));
      ring.strokeCircle(player.x, player.y, radius * zoom);
    }
    if (this.burst) {
      const t = this.burst.age / 0.4;
      ring.lineStyle(6 * (1 - t) + 1, 0xffffff, 1 - t);
      ring.strokeCircle(player.x, player.y, (RING_BODY + 120 * Math.sqrt(t)) * zoom);
    }
  }
}
