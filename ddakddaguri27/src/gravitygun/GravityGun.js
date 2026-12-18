import * as Phaser from 'phaser';
import { playTone } from '../penrose/sound.js';
import { GunFx } from './GunFx.js';
import { GunSprite, HAND_HEIGHT } from './GunSprite.js';
import { accelerate, limit, limitsAt, strengthToward } from './limits.js';
import { PULL_COLOR, PUSH_COLOR, drawReticle } from './reticle.js';
import {
  AIM_SLACK, BREAK_RANGE, CATCH_SPEED, CHARGE, DOCK_DROP, DOCK_GAP, DRAIN_AIR, DRAIN_GROUND, HOVER_FALL, JAM_SLOPE, JAM_UP,
  PLATFORM_ACCEL, PLATFORM_SPEED, RANGE, RECOIL_ACCEL, RECOIL_SPEED, REEL_ACCEL, REEL_HOP, REEL_SAG, REEL_SIDE, REEL_SPEED, STICKY_TIME,
  WEAK_RANGE,
} from './tuning.js';

// 중력건. 발판을 겨누고 누르고 있는 동안 힘이 걸린다. 좌클릭은 당기기, 우클릭은 밀기.
// - 가벼운 조각: 조각이 움직인다. 땅에서 당기면 서 있는 발판 끝에 와서 붙고, 공중에서 당기면 발밑으로 온다.
// - 나머지 모든 발판: 당기면 내가 끌려간다(땅에서도). 공중에서 밀면 내가 튕겨 나간다.
// 에너지는 펜로즈를 쓰거나 에너지 셀을 주우면 찬다(charge). 펜로즈는 깊이 떨어질수록 많이 찬다.
// 블랙홀에 가까우면 방향마다 힘이 약해진다(limits.js). 위로 끌어올리는 힘이 가장 먼저 꺾인다.
// 팀원의 프로토타입(tina 폴더)에서 가져와 이 게임의 중력과 극좌표에 맞췄다.
// 위치는 블랙홀 기준이고, 방향은 around(오른쪽이 +, px)와 out(블랙홀 반대쪽이 +, px)으로 나타낸다.

const DEAD_COLOR = 0xff6a6a;
const IDLE_COLOR = 0xa9b8c8;
const JAMMED_COLOR = 0xa98bff; // 블랙홀이 방해하는 만큼의 눈금. 보라 띠와 같은 색
const GAIN_COLOR = 0xc9a6ff; // 지금 펜로즈를 쓰면 찰 에너지
const POWER_BARS = 5;
const EDGE = 40; // 끌려가서 내려앉는 곳은 발판 끝에서 이만큼 안쪽(px)
const ARRIVE = 24; // 이만큼 가까우면 도착한 것으로 친다(px)
const LIFT = 26; // 발판 윗면보다 이만큼 위로 끌려간다(px)
const UNDER_FEET = 10; // 공중에서 부른 발판이 자리 잡는 발밑 거리(px)
const SNAP = 50; // 부른 발판이 이만큼 가까우면 몸도 발판 쪽으로 끌려 내려앉는다(px)
const FOLLOW = 7; // 클수록 목표 가까이까지 빠르게 온다
const JAM_TICK = 0.07; // 위로 억지로 당기는 동안 끊기는 소리의 간격(초)

const { Clamp, Linear } = Phaser.Math;
const { Wrap } = Phaser.Math.Angle;

// 위치 from에서 to까지 { around, out, distance }
function between(from, to) {
  const around = Wrap(to.angle - from.angle) * ((from.radius + to.radius) / 2);
  const out = to.radius - from.radius;
  return { around, out, distance: Math.hypot(around, out) };
}

// 발판 윗면에서 spot에 가장 가까운 곳. 끝에서 inset(px)만큼 안쪽까지만 본다.
function nearestOn(platform, spot, inset = 0) {
  const half = Math.max(0, platform.length / 2 - inset) / platform.radius;
  const offset = Clamp(Wrap(spot.angle - platform.angle), -half, half);
  return { angle: platform.angle + offset, radius: platform.radius };
}

// score가 가장 작은 것. 모두 Infinity면 null
function closest(items, score) {
  let best = null;
  let bestScore = Infinity;
  for (const item of items) {
    const value = score(item);
    if (value < bestScore) [best, bestScore] = [item, value];
  }
  return best;
}

// 겨눈 선 ray에서 to가 옆으로 벗어난 거리(px). 선에 걸리지 않으면 Infinity
function offRay(ray, to) {
  const length = ray.distance || 1;
  const along = (to.around * ray.around + to.out * ray.out) / length;
  const aside = Math.abs(to.around * ray.out - to.out * ray.around) / length;
  return along > 15 && along < length + AIM_SLACK && aside < AIM_SLACK / 2 ? aside : Infinity;
}

export class GravityGun {
  constructor(scene, platforms) {
    this.scene = scene;
    this.platforms = platforms;
    this.lines = scene.add.graphics();
    this.fx = new GunFx(scene);
    this.sprite = new GunSprite(scene);
    scene.input.mouse.disableContextMenu();
    this.reset();
  }

  reset() {
    this.owned = false; // 총을 쓸 수 있는 동안인지
    this.hovered = null; // 겨눈 발판
    this.tooFar = false; // 겨눈 발판이 사거리 밖인지
    this.sticky = 0;
    this.target = null; // 잡고 있는 발판
    this.energy = 0;
    this.shown = 0; // 화면에 보이는 에너지. 찰 때 부드럽게 따라온다
    this.sinceCharge = Infinity; // 마지막으로 찬 뒤 지난 시간(초)
    this.limits = limitsAt(Infinity); // 지금 높이에서 방향별로 나오는 출력 { up, side, down }(0~1)
    this.heading = null; // 이번 스텝에 힘을 쓰는 방향 { around, out }
    this.strength = 1; // 그 방향으로 나오는 출력(0~1). 약하면 빔이 가늘어진다
    this.jammed = false; // 블랙홀 가까이에서 위로 억지로 당기는 중인지
    this.freeFor = Infinity; // 억지로 당기지 않은 채 지난 시간(초)
    this.armed = false; // 버튼을 새로 눌러야 다시 잡는다
    this.sinceHum = 0;
    this.fx.reset();
  }

  // 잡은 발판에서 빔이 닿는 곳(블랙홀 기준)을 알려 주는 함수. 놓은 뒤에도 쓸 수 있다.
  gripSpot() {
    const { target, grip } = this;
    return () => ({ angle: target.angle + grip / target.radius, radius: target.radius - 5 });
  }

  // 누르고 있는 버튼: 'pull', 'push' 또는 null
  get trigger() {
    const pointer = this.scene.input.activePointer;
    if (pointer.leftButtonDown()) return 'pull';
    return pointer.rightButtonDown() ? 'push' : null;
  }

  // 물리 스텝마다 발판과 주인공이 움직이기 전에 부른다.
  // owned: 총을 들고 조작할 수 있는지, aim: 마우스가 가리키는 위치 { angle, radius }
  step(dt, player, aim, owned) {
    if (this.owned && !owned) this.release(player);
    if (!owned) this.hovered = null;
    this.owned = owned;
    if (!owned) {
      this.jammed = false;
      return;
    }
    this.limits = limitsAt(player.centerRadius);

    const { trigger } = this;
    if (!trigger) this.armed = true;
    this.look(dt, player, aim);
    if (this.target) {
      const gone = !this.target.grabbable || this.reachTo(player, this.target) > this.rangeTo(this.target) * BREAK_RANGE;
      const boarded = player.grounded && player.standingOn === this.target;
      if (trigger !== this.action || gone || boarded) this.release(player, gone || boarded);
    } else if (trigger && this.armed && this.hovered && !this.empty) {
      this.grab(trigger, player, aim);
    }

    this.spend(dt, player);
    this.heading = null;
    if (this.target) {
      this.target.held = true;
      if (this.action === 'pull') this.pull(dt, player);
      else this.push(dt, player);
    }
    this.feel(dt);
  }

  // 이번 스텝에 쓴 힘의 방향으로 출력이 얼마나 나왔는지, 위로 억지로 당기고 있는지
  feel(dt) {
    const { heading, limits } = this;
    const size = heading ? Math.hypot(heading.around, heading.out) : 0;
    const wasJammed = this.jammed;
    this.strength = heading ? strengthToward(heading, limits) : 1;
    this.jammed = size > 0 && limits.up < JAM_UP && heading.out / size > JAM_SLOPE;
    // 막히는 순간의 '턱' 소리. 들락날락할 때마다 울리지 않게 잠깐 풀려 있었을 때만 낸다
    if (this.jammed && !wasJammed && this.freeFor > 0.25) playTone(this.scene, 'sawtooth', 0.09, 260, 110, 0.05);
    this.freeFor = this.jammed ? 0 : this.freeFor + dt;
  }

  get empty() {
    return this.energy <= 0;
  }

  // 펜로즈를 쓰거나 에너지 셀을 주운 순간. strength = 펜로즈 세기 또는 셀의 양(0~1)
  charge(strength) {
    this.energy = this.after(strength);
    this.sinceCharge = 0;
  }

  // 그 세기로 펜로즈를 쓰면 차 있을 에너지
  after(strength) {
    return Math.min(1, this.energy + CHARGE * strength);
  }

  rangeTo({ weight, wave }) {
    return RANGE[wave ? 'wave' : weight] * Linear(WEAK_RANGE, 1, this.limits.side);
  }

  reachTo(player, platform) {
    const body = { angle: player.angleAround, radius: player.centerRadius };
    return between(body, nearestOn(platform, body)).distance;
  }

  // 겨눈 발판을 찾는다. 마우스 가까이에 발판이 있으면 그것만 보고, 없으면 겨눈 방향에 걸리는 것을 고른다.
  look(dt, player, aim) {
    if (this.target) return;
    const others = this.platforms.filter(
      (platform) => platform.grabbable && platform.radius !== Infinity && !(player.grounded && platform === player.standingOn),
    );
    const inRange = (platform) => this.reachTo(player, platform) <= this.rangeTo(platform);
    const toMouse = (platform) => between(aim, nearestOn(platform, aim)).distance;
    const pointed = closest(others, (platform) => (toMouse(platform) <= AIM_SLACK ? toMouse(platform) : Infinity));
    this.tooFar = pointed !== null && !inRange(pointed);

    const body = { angle: player.angleAround, radius: player.centerRadius };
    const ray = between(body, aim);
    const found = pointed
      ? !this.tooFar && pointed
      : closest(others.filter(inRange), (platform) => offRay(ray, between(body, nearestOn(platform, aim))));
    if (found) this.sticky = STICKY_TIME;
    else this.sticky -= dt;
    if (found || this.sticky <= 0) this.hovered = found || null;
  }

  grab(action, player, aim) {
    this.target = this.hovered;
    this.action = action;
    this.grip = Wrap(nearestOn(this.target, aim, 12).angle - this.target.angle) * this.target.radius; // 빔이 닿는 곳
    this.fx.burst('lock', this.gripSpot(), action === 'pull');
    playTone(this.scene, 'triangle', 0.14, action === 'pull' ? 620 : 420, action === 'pull' ? 980 : 260, 0.08);
  }

  // rearm: 버튼을 떼었다 다시 눌러야 하는지
  release(player, rearm = false) {
    if (!this.target) return;
    if (player.reeling) {
      player.reeling = false;
      player.glide = null;
      player.flung = true; // 끌려가던 기세가 남는다
    }
    this.fx.burst('release', this.gripSpot(), this.action === 'pull');
    this.target = null;
    if (rearm) this.armed = false;
  }

  spend(dt, player) {
    if (!this.target) return;
    this.energy -= (player.grounded ? DRAIN_GROUND : DRAIN_AIR) * dt;
    this.hum(dt);
    if (this.energy > 0) return;
    this.energy = 0;
    playTone(this.scene, 'sawtooth', 0.2, 240, 85, 0.06);
    this.release(player, true);
  }

  hum(dt) {
    this.sinceHum += dt;
    if (this.sinceHum < (this.jammed ? JAM_TICK : 0.09)) return;
    this.sinceHum = 0;
    if (this.jammed) {
      const pitch = 70 + 60 * Math.random(); // 힘이 걸리다 말다 하는 지직거림
      playTone(this.scene, 'square', 0.035, pitch * 2, pitch, 0.05);
      return;
    }
    const pitch = (this.action === 'pull' ? 110 : 145) + 50 * (1 - this.energy);
    playTone(this.scene, 'triangle', 0.16, pitch, pitch * 1.05, 0.045);
  }

  pull(dt, player) {
    const { target } = this;
    if (target.weight !== 'light') {
      if (!(player.grounded && player.crouching)) this.reel(dt, player); // 낮은 터널 안에서는 끌려 올라가지 않는다
    } else if (player.grounded) {
      const { around, out } = between(target, this.dock(player, target));
      this.drive(dt, around, out, PLATFORM_SPEED[target.weight] / Math.sqrt(target.mass), PLATFORM_ACCEL[target.weight]);
    } else {
      this.callUnder(dt, player);
    }
  }

  // 땅에서 당긴 발판이 멈출 자리: 서 있는 발판의 끝, 거의 같은 높이
  dock(player, target) {
    const floor = player.standingOn;
    const side = Math.sign(Wrap(target.angle - player.angleAround)) || 1;
    const reach = floor.length / 2 + DOCK_GAP + target.length / 2;
    return { angle: floor.angle + (side * reach) / floor.radius, radius: floor.radius - DOCK_DROP };
  }

  // 발판을 (around, out)만큼 떨어진 곳으로 몰아간다. 가까워지면 느려진다.
  // base = 함께 움직일 속도. 여기에는 출력 제한을 걸지 않는다. 걸면 움직이는 주인공을 영영 못 따라잡는다.
  drive(dt, around, out, speed, accel, base = { around: 0, out: 0 }) {
    const distance = Math.hypot(around, out) || 1;
    const wanted = Math.min(speed, distance * FOLLOW) / distance;
    this.heading = { around, out };
    const toward = limit({ around: around * wanted, out: out * wanted }, this.limits);
    this.steer(this.target, { around: base.around + toward.around, out: base.out + toward.out }, accel * dt);
  }

  // 발판의 속도를 goal 쪽으로 최대 change(px/s)만큼 바꾼다. 출력이 약한 방향으로는 느리게 바뀐다.
  steer(platform, goal, change) {
    const now = { around: platform.speedAround, out: platform.speedOut };
    const next = accelerate(now, goal, change, this.limits);
    platform.speedAround = next.around;
    platform.speedOut = next.out;
  }

  // 가벼운 발판을 발밑으로 부른다. 주인공은 빔에 매달려 천천히 떨어지고, 발판이 다 오면 서로 끌려 붙는다.
  // 빔에 매달리는 것도 위로 버티는 힘이라, 위 출력이 약하면 그만큼 빨리 떨어진다.
  callUnder(dt, player) {
    player.fallSpeed = Math.min(player.fallSpeed, HOVER_FALL / this.limits.up);
    const under = { angle: player.angleAround, radius: player.radius - UNDER_FEET };
    const { around, out, distance } = between(this.target, under);
    const speed = { around: player.speedAround, out: -player.fallSpeed };
    if (distance < SNAP) {
      // 다 왔으면 발판은 함께 떨어지지 않고 버텨서 받쳐 준다. 같은 속도로 떨어지면 영영 밟히지 않는다.
      player.fallSpeed = Math.min(HOVER_FALL, player.fallSpeed + REEL_ACCEL * this.limits.down * dt);
      speed.out = 0;
    }
    this.drive(dt, around, out, CATCH_SPEED, PLATFORM_ACCEL.light * 3, speed);
  }

  // 발판 위로 끌려간다. 제 힘이면 중력을 다 이기고, 위 출력이 약하면 조금 처지고 위로는 오르지 못한다.
  reel(dt, player) {
    const feet = { angle: player.angleAround, radius: player.radius };
    const spot = nearestOn(this.target, feet, EDGE);
    const { around, out, distance } = between(feet, { angle: spot.angle, radius: spot.radius + LIFT });
    if (distance < ARRIVE) {
      this.release(player, true);
      player.speedAround *= 0.25;
      player.fallSpeed = 60;
      player.peak = player.radius;
      return;
    }
    if (player.grounded) player.fallSpeed = -REEL_HOP;
    player.reeling = true;
    player.speedAround += player.carry;
    player.carry = 0;
    player.glide = Math.min(REEL_SAG, 1 - this.limits.up);
    player.launched = false;
    player.jumpHold = 0;
    const speed = Math.min(REEL_SPEED, 160 + distance * FOLLOW) / distance;
    this.heading = { around, out };
    const now = { around: player.speedAround, out: -player.fallSpeed };
    const limits = { ...this.limits, side: Math.max(REEL_SIDE, this.limits.side) };
    const next = accelerate(now, { around: around * speed, out: out * speed }, REEL_ACCEL * dt, limits);
    player.speedAround = next.around;
    player.fallSpeed = -next.out;
  }

  push(dt, player) {
    const { target } = this;
    const body = { angle: player.angleAround, radius: player.centerRadius };
    const { around, out, distance } = between(body, player.grounded ? target : nearestOn(target, body));
    const away = { around: around / (distance || 1), out: out / (distance || 1) };
    const speed = PLATFORM_SPEED[target.weight] / Math.sqrt(target.mass); // 합쳐진 조각은 더 느리다
    this.heading = away;
    const goal = limit({ around: away.around * speed, out: away.out * speed }, this.limits);
    this.steer(target, goal, PLATFORM_ACCEL[target.weight] * dt);
    if (player.grounded) return;

    // 반동은 미는 쪽의 반대로 튄다. 위로 튀는 힘이 약하면 옆으로 눕는다.
    const back = { around: -away.around, out: -away.out };
    this.heading = back;
    const kickTo = limit(back, this.limits);
    const change = RECOIL_ACCEL[target.weight] * dt;
    const leaving = player.speedAround * back.around - player.fallSpeed * back.out; // 이미 멀어지는 속도
    const kick = Math.min(change, Math.max(0, RECOIL_SPEED - leaving));
    player.speedAround += kickTo.around * kick;
    player.fallSpeed -= kickTo.out * kick;
    player.flung = true;
  }

  // project(angle, radius) → 화면 위치, mouse: 화면에서의 마우스 위치
  // gain: 지금 펜로즈를 쓰면 얻을 세기(0~1). 떨어지는 중이 아니면 0
  draw(dt, player, zoom, project, mouse, gain) {
    this.lines.clear();
    this.sinceCharge += dt;
    this.shown += (this.energy - this.shown) * (1 - Math.exp(-14 * dt));
    this.sprite.setVisible(this.owned && player.alive);
    if (!this.owned || !player.alive) {
      this.fx.draw(dt, null, zoom, project);
      return;
    }

    const hand = project(player.angleAround, player.radius + HAND_HEIGHT);
    const { target } = this;
    const spot = target && this.gripSpot()();
    const grip = spot && project(spot.angle, spot.radius);
    this.sprite.setActive(target !== null);
    const goal = grip ?? mouse;
    const muzzle = this.sprite.aim(hand, zoom, Math.atan2(goal.y - hand.y, goal.x - hand.x));
    player.setFlipX(goal.x < hand.x);

    const aimed = target ?? this.hovered;
    const color = target ? (this.action === 'pull' ? PULL_COLOR : PUSH_COLOR) : 0xffffff;
    if (aimed) this.outline(aimed, color, target ? 1 : 0.7, zoom, project);
    const link = target && {
      from: muzzle, to: grip, pull: this.action === 'pull', held: true, power: this.strength, jam: this.jammed,
    };
    this.fx.draw(dt, link, zoom, project);
    const dead = this.empty || (this.tooFar && !target);
    drawReticle(this.lines, mouse.x, mouse.y, 15, dead ? DEAD_COLOR : aimed ? color : IDLE_COLOR);
    this.drawEnergy(mouse);
    this.drawPower(mouse);
    this.drawTank(project(player.angleAround, player.centerRadius), zoom, gain);
  }

  // 겨눈 발판의 윗면과 양 끝을 밝힌다.
  outline(platform, color, alpha, zoom, project) {
    const { start, end, radius } = platform;
    const points = Array.from({ length: 9 }, (_, i) => project(start + ((end - start) * i) / 8, radius + 3));
    this.lines.lineStyle(3 * zoom, color, alpha).strokePoints(points);
    for (const [edge, inward] of [[start, 10], [end, -10]]) {
      const corner = [[inward, 3], [0, 3], [0, -16], [inward, -16]];
      this.lines.strokePoints(corner.map(([x, y]) => project(edge + x / radius, radius + y)));
    }
  }

  // 조준선 아래의 눈금이 지금 높이에서 옆으로 나오는 출력이다. 블랙홀이 방해하는 만큼 보라색으로 꺼지고 떨린다.
  // 위로 나오는 출력은 이보다 더 약하다(tuning.js의 LIMITS).
  drawPower({ x, y }) {
    const lit = this.limits.side * POWER_BARS;
    const width = 0.3; // 눈금 하나의 너비(rad)
    for (let i = 0; i < POWER_BARS; i++) {
      const from = Math.PI / 2 + (POWER_BARS / 2 - i) * (width + 0.07);
      const full = Clamp(lit - i, 0, 1);
      const jitter = full < 0.5 ? Math.random() * 2 : 0;
      this.lines.lineStyle(5, full < 0.5 ? JAMMED_COLOR : PULL_COLOR, full < 0.5 ? 0.35 : 0.5 + 0.5 * full);
      this.lines.beginPath().arc(x, y, 41 + jitter, from - width, from).strokePath();
    }
  }

  // 조준선 둘레의 고리가 남은 에너지다.
  drawEnergy({ x, y }) {
    const top = -Math.PI / 2;
    this.lines.lineStyle(4, 0x0e1f3e, 0.7).strokeCircle(x, y, 31);
    this.lines.lineStyle(4, this.empty ? DEAD_COLOR : PULL_COLOR, 1);
    this.lines.beginPath().arc(x, y, 31, top, top + Math.PI * 2 * this.shown).strokePath();
  }

  // 주인공 왼쪽의 휜 막대도 남은 에너지다. 떨어지는 동안에는 지금 튀면 찰 만큼이 보라색으로 차오른다.
  drawTank({ x, y }, zoom, gain) {
    const radius = 46 * zoom;
    const bottom = Math.PI * 0.72;
    const span = Math.PI * 0.56;
    const bar = (from, to, width, color, alpha) => {
      if (to - from < 0.01) return;
      this.lines.lineStyle(width * zoom, color, alpha);
      this.lines.beginPath().arc(x, y, radius, bottom + span * from, bottom + span * to).strokePath();
    };
    bar(-0.03, 1.03, 13, 0x0a1428, 0.75);
    if (gain > 0) bar(this.shown, this.after(gain), 7, GAIN_COLOR, 0.95);
    const flash = Math.max(0, 1 - this.sinceCharge / 0.5);
    bar(0, this.shown, 7 + 7 * flash, flash > 0.4 ? 0xffffff : PULL_COLOR, 1);
  }
}
