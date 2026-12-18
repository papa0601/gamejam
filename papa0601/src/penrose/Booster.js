import * as Phaser from 'phaser';
import { DiveTime, boostHeat, boostPower, boostReach, closeness, dangerLevel } from './rules.js';
import {
  DOT_GAP, EFFECT_SCALE, ERGO_WIDTH, HEAVY_WEIGHT, HOVER, LIGHT_WEIGHT, PICKUP_DISTANCE, PREVIEW_STEPS, PUSH_SPEED, RETURN_TIME,
} from './tuning.js';

// 잔해를 던져 튀어 오르는 부스터. 잔해를 들고 떨어지는 중에 Space를 누르면 쓴다. 있는 곳에 따라 물리가 바뀐다.
// - 에르고스피어 안: 펜로즈 부스트. 높은 데서 떨어져 블랙홀에 바짝 붙어 누를수록 크게 튄다. 늦으면 삼켜진다.
// - 에르고스피어 밖: 운동량 보존. 잔해를 아래로 민 반동으로 떠오른다. 무거울수록 멀리 간다.
//
// 이 폴더 밖의 코드는 가져오지 않는다. 게임에 맞춰야 하는 것은 생성자 options와 player로 받는다(README 참고).
const LIGHT = { weight: LIGHT_WEIGHT, frames: [0, 1, 2, 3], height: 18, color: 0xd9ccff, glow: 84, arrows: 1 };
const HEAVY = { weight: HEAVY_WEIGHT, frames: [4, 5, 6, 7, 8, 9, 10, 11], height: 28, color: 0x9c8fd0, glow: 120, arrows: 2 };
const CARRY_SIDE = 30; // 든 잔해가 몸 왼쪽으로 떨어진 거리
const TRAIL_SPEED = 350; // 이보다 빠르게 솟는 동안 빛 꼬리를 남긴다

const ERGO_LIGHT = 0xa98bff;
const PUSH_COLOR = 0xa9d4ff;
const GOAL_COLOR = 0xffe08a; // 이대로 쏘면 목표에 닿는다

// 'penrose-particles' 시트: 한 줄에 점, 마름모, 십자 빛, 파편, 긴 꼬리, 부스러기. 줄은 주황, 파랑, 보라
const SPARK_FRAMES = [0, 1, 2, 3, 5, 6, 7, 8, 12, 13, 15];
const STREAK_FRAMES = [3, 4, 4, 9, 10];
const STREAK_LEAN = -Math.PI / 4; // 꼬리 그림이 오른쪽 위를 보고 있어서 세워 준다

const { Clamp, Linear } = Phaser.Math;
const { KeyCodes } = Phaser.Input.Keyboard;

export class Booster {
  // world: 원점이 블랙홀 중심인 컨테이너. 
  // 필요한 텍스처: 'glow'(둥근 빛), 'debris'와 'penrose-particles'(시트)
  // options:
  //   hole                         size = 블랙홀의 지금 반지름(px). 커지거나 작아져도 된다
  //   spots                        잔해를 둘 곳 [{ angle(rad), radius(발판 윗면, px), heavy, group }]. group은 enable로 켜고 끈다
  //   speedToReach(from, to)       거리 from에서 쏘아 정점이 to가 되는 속도(px/s). 게임의 중력에 맞춘다
  //   blocked(player)              키를 눌러도 쓰면 안 되는 순간인지(점프가 먼저이거나 연출 중)
  //   inShaft(player)              블랙홀까지 막는 발판 없이 떨어지는 중인지
  //   predict(speed, scaleAt, n)   그 속도로 쏘면 날아갈 n스텝의 궤적 { points, end, apex }
  constructor(scene, world, { hole, spots, speedToReach, blocked, inShaft, predict }) {
    this.hole = hole;
    this.speedToReach = speedToReach;
    this.blocked = blocked;
    this.inShaft = inShaft;
    this.predictFlight = predict;
    this.diveTime = new DiveTime();
    this.debris = spots.map(({ angle, radius, heavy, group }, index) => {
      const kind = heavy ? HEAVY : LIGHT;
      const glow = scene.add.image(0, 0, 'glow').setTint(ERGO_LIGHT).setBlendMode(Phaser.BlendModes.ADD);
      const chunk = scene.add.image(0, 0, 'debris', kind.frames[index % kind.frames.length]);
      world.add([glow, chunk]);
      return { kind, group, off: false, home: { angle, radius: radius + HOVER }, glow, chunk };
    });
    this.sparks = scene.add.particles(0, 0, 'penrose-particles', {
      emitting: false,
      frame: SPARK_FRAMES,
      lifespan: { min: 300, max: 700 },
      speed: { min: 40, max: 280 },
      rotate: { min: 0, max: 360 },
      scale: { start: EFFECT_SCALE, end: 0.2 * EFFECT_SCALE },
    });
    this.streakTurn = 0;
    this.streaks = scene.add.particles(0, 0, 'penrose-particles', {
      emitting: false,
      frame: STREAK_FRAMES,
      lifespan: { min: 250, max: 500 },
      x: { min: -14, max: 14 },
      y: { min: -14, max: 14 },
      speed: { min: 0, max: 25 },
      rotate: { onEmit: () => Phaser.Math.RadToDeg(this.streakTurn) },
      scale: { start: EFFECT_SCALE, end: 0.4 * EFFECT_SCALE },
      alpha: { start: 1, end: 0 },
    });
    world.add([this.sparks, this.streaks]);
    this.hud = scene.add.graphics();

    const key = scene.input.keyboard.addKey(KeyCodes.SPACE);
    key.setEmitOnRepeat(false).on('down', () => (this.pressed = true));
    this.reset();
  }

  get holeSize() {
    return this.hole.size;
  }

  reset() {
    this.held = null;
    this.time = 0;
    this.pressed = false;
    this.trailing = false;
    this.preview = null;
    this.diveTime.reset();
    this.debris.forEach((item) => this.float(item));
  }

  // 그 무리의 잔해를 켜거나 끈다.
  enable(group, on) {
    for (const item of this.debris) if (item.group === group && item !== this.held) item.off = !on;
  }

  float(item) {
    Object.assign(item, { state: 'floating', angle: item.home.angle, radius: item.home.radius, speed: 0, turn: 0 });
  }

  // 지금 키를 누르면 쓰게 될 모드: 'penrose', 'push', 또는 잔해가 없으면 null
  mode(player) {
    if (!this.held || !player.alive) return null;
    return player.centerRadius <= this.holeSize + ERGO_WIDTH ? 'penrose' : 'push';
  }

  // 점프와 같은 키라서, 떨어지는 중이고 점프할 순간이 아닐 때만 쓸 수 있다.
  usable(player) {
    return !player.grounded && player.fallSpeed > 0 && !this.blocked(player);
  }

  // 게임 시간의 빠르기. 물리 스텝의 dt에 곱한다.
  get timeScale() {
    return this.diveTime.scale;
  }

  closeness(player) {
    return this.mode(player) === 'penrose' ? closeness(player.centerRadius, this.holeSize) : 0;
  }

  power(player) {
    return boostPower(player.drop, this.closeness(player));
  }

  heat(player) {
    return boostHeat(player.drop, this.closeness(player));
  }

  danger(player) {
    if (this.mode(player) !== 'penrose' || player.fallSpeed <= 0) return 0;
    return dangerLevel(player.centerRadius - this.holeSize);
  }

  // 순서: 물리 스텝마다 step → 주인공 이동 → afterMove
  // 키를 썼으면 { kind: 'penrose' | 'push', power: 연출 세기 0~1, apex, strength: 펜로즈일 때 정점과 규칙상의 세기 0~1 }, 아니면 null을 돌려준다.
  step(dt, player) {
    this.time += dt;
    this.debris.forEach((item) => this.stepDebris(item, dt, player));
    player.diving = this.held !== null;

    this.trailing &&= player.alive && player.fallSpeed < -TRAIL_SPEED;
    if (this.trailing) this.emitAt(this.streaks, player.angleAround, player.centerRadius, 1);

    const mode = this.pressed && this.usable(player) ? this.mode(player) : null;
    this.pressed = false;
    if (!mode) return null;

    const result = mode === 'penrose' ? this.penrose(player) : this.push(player);
    this.trailing = true;
    this.emitAt(this.sparks, player.angleAround, player.radius, Math.round(6 + 28 * result.power));
    this.drop();
    return result;
  }

  afterMove(player) {
    const penrose = this.mode(player) === 'penrose';
    if (penrose && this.inShaft(player)) {
      this.diveTime.dive(player.centerRadius - this.holeSize, player.fallSpeed);
    } else {
      this.diveTime.release();
    }
    // 다이빙 중에는 "지금 누르면 이렇게 날아간다"를 미리 계산해 둔다.
    const diving = penrose && !player.grounded && player.fallSpeed > 0;
    this.preview = diving ? this.predict(player) : null;
  }

  // 지금 펜로즈 부스트를 쓰면 튀어 나갈 속도(px/s)
  penroseSpeed(player) {
    return this.launchSpeed(player.drop, player.centerRadius);
  }

  // drop만큼 떨어져 중심에서 from(px)인 곳에서 쓸 때의 속도(px/s)
  launchSpeed(drop, from) {
    return this.speedToReach(from, boostReach(drop, closeness(from, this.holeSize), from, this.holeSize));
  }

  predict(player) {
    const scaleAt = (step) => this.diveTime.scaleAfter(step);
    return this.predictFlight(this.penroseSpeed(player), scaleAt, PREVIEW_STEPS);
  }

  penrose(player) {
    const strength = this.power(player);
    const power = Math.sqrt(strength); // 약한 부스트도 손맛은 나게
    const { apex } = this.predict(player);
    player.launch(this.penroseSpeed(player));
    return { kind: 'penrose', power, apex, strength };
  }

  // 솟는 중이면 에너지를 더한다. 그래서 언제 눌러도 닿는 높이가 거의 같다.
  push(player) {
    const rising = Math.max(-player.fallSpeed, 0);
    const { weight } = this.held.kind;
    player.launch(Math.hypot(rising, PUSH_SPEED * weight));
    return { kind: 'push', power: 0.2 * weight };
  }

  stepDebris(item, dt, player) {
    if (item.off) return;
    item.turn += { floating: 0.6, held: 0, falling: 9, gone: 0 }[item.state] * dt;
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

  emitAt(emitter, angle, radius, count) {
    this.streakTurn = angle + STREAK_LEAN;
    emitter.emitParticleAt(Math.sin(angle) * radius, -Math.cos(angle) * radius, count);
  }

  // project(angle, radius): 블랙홀 기준 위치를 화면 위치 { x, y, lean }로 바꾸는 함수
  draw(player, zoom, project) {
    const playerHeat = this.heat(player);
    for (const item of this.debris) {
      const bob = item.state === 'floating' ? Math.sin(this.time * 2.4 + item.home.angle * 5) * 4 : 0;
      const radius = item.radius + bob;
      const x = Math.sin(item.angle) * radius;
      const y = -Math.cos(item.angle) * radius;
      const alpha = item.off || item.state === 'gone' ? 0 : Clamp((radius - this.holeSize + 60) / 60, 0, 1);
      const heat = item.state === 'held' ? playerHeat : 0; // 블랙홀에 가까울수록 달아오른다
      const size = item.kind.glow * (1 + 2 * heat);
      item.chunk.setPosition(x, y).setRotation(item.angle + item.turn).setAlpha(alpha);
      item.glow.setPosition(x, y).setDisplaySize(size, size).setAlpha((0.6 + 0.4 * heat) * alpha);
    }

    this.hud.clear();
    if (this.preview) this.drawPreview(player, zoom, project);
    if (this.mode(player) === 'push' && this.usable(player)) this.drawArrow(zoom, project);
  }

  // 점선 궤적. 점은 날아갈 방향으로 흐르고, 세게 튈수록 밝고 굵다.
  drawPreview(player, zoom, project) {
    const { points, end } = this.preview;
    const heat = this.heat(player);
    const color = end === 'goal' ? GOAL_COLOR : heat > 0.6 ? 0xffffff : LIGHT.color;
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

    // 도착하는 곳: 발판에 내려앉거나 목표에 닿는 자리
    if (end !== 'land' && end !== 'goal') return;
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
    this.hud.fillStyle(PUSH_COLOR, 0.95);
    for (let i = 0; i < kind.arrows; i++) {
      const top = radius - kind.height / 2 - 7 - 11 * i + bounce;
      const left = project(angle - 9 / radius, top);
      const right = project(angle + 9 / radius, top);
      const tip = project(angle, top - 10);
      this.hud.fillTriangle(left.x, left.y, right.x, right.y, tip.x, tip.y);
    }
  }
}
