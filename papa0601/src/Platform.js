import { CHIP_KICK, CHIP_THRUST } from './gimmicks/tuning.js';

// 발판 하나. 무게에 따라 중력건에 끌려오는 정도가 다르다.
//   fixed = 움직이지 않음, heavy = 거의 꿈쩍하지 않음, light = 쉽게 끌려옴
// 위치는 가운데 angle(rad)과 radius(중심에서 윗면까지, px). 높이가 바뀌어도 길이(px)는 그대로다.
// 한번 움직인 발판은 그 자리에 남고, 죽어서 다시 시작할 때 처음 자리로 돌아간다.
// 지나온 발판은 무너져(collapse) 블랙홀로 떨어진다. radius가 Infinity면 없는 발판이다.

const LANDING_SHARE = 0.7; // 내려앉을 때는 뛸 때의 이만큼만 밀린다
const SINK_DRAG = 1; // 뛰고 난 발판이 가라앉다 멈추는 정도. 작을수록 오래 가라앉는다
const DRAG = 3.2; // 손을 떼면 멈추는 정도. 클수록 금방 선다
const DIP_SPRING = 60; // 출렁이는 방식에서 다시 떠오르는 힘
const LOWEST = 480; // 발판이 있을 수 있는 높이의 범위(px)
const HIGHEST = 3000;
const COLLAPSE_PULL = 260; // 무너진 발판이 떨어지는 가속(px/s²)
const SWALLOWED = 270; // 이보다 낮아지면 삼켜진다(px)

// 반작용 방식: 'drift' = 실제로 밀려 가라앉음, 'bounce' = 출렁였다 제자리로 돌아옴(비교용, ReactionToggle.js)
export const reaction = { mode: 'drift' };

export class Platform {
  // arc = [시작, 끝] 각도(rad)
  // 나머지 값의 뜻은 rings.js의 ROUTE에 있다.
  constructor({ name, radius, arc, weight = 'fixed', step = false, wave = false, shelter = null, fork = null, secret = false, veiled = false, wide = false, junk = 0 }) {
    this.name = name;
    this.weight = weight;
    this.stone = step; // 징검다리인지
    this.wave = wave;
    this.shelter = shelter;
    this.fork = fork;
    this.secret = secret;
    this.veiled = veiled;
    this.wide = wide;
    this.junk = junk;
    this.loose = false; // 뭉친 쓰레기가 흩어져 있어 밟을 수 없는지(gimmicks/Junk.js)
    this.drift = 0; // 늘 흘러가는 빠르기(px/s). 여기서 뛰면 물려받는다(gimmicks/Orbit.js)
    this.behind = false; // 파편 고리의 뒤쪽에 있어 밟을 수 없는지. depth = 뒤로 물러난 정도(0~1), behindIn = ahead초 뒤에 그런지(gimmicks/Orbit.js)
    this.depth = 0;
    this.behindIn = null;
    this.path = null; // 정해진 길로 움직이면, 지금부터 몇 초 뒤의 각도를 알려 주는 함수
    this.home = { angle: (arc[0] + arc[1]) / 2, radius, length: (arc[1] - arc[0]) * radius, mass: 1 }; // mass = 합쳐진 조각의 수(gimmicks/Chips.js)
    this.reset();
  }

  reset() {
    Object.assign(this, this.home);
    this.radiusBefore = this.radius; // 이번 스텝에 움직이기 전의 높이
    this.moved = { angle: 0, radius: 0 }; // 이번 스텝에 움직인 만큼
    this.speedAround = 0; // px/s, 오른쪽이 +
    this.speedOut = 0; // px/s, 블랙홀 반대쪽이 +
    this.held = false; // 이번 스텝에 중력건이 붙잡고 있는지
    this.touched = false; // 중력건으로 건드린 적이 있는지
    this.rest = null; // 출렁이는 동안 되돌아올 높이
    this.sinking = false; // 뛰고 난 반작용으로 가라앉는 중인지
    this.collapsing = 0; // 무너져 떨어지는 속도(px/s). 0이면 멀쩡하다
  }

  collapse() {
    if (this.collapsing === 0 && this.radius !== Infinity) this.collapsing = 20;
  }

  // 이미 삼켜져서 없는 발판으로 만든다.
  vanish() {
    this.reset();
    this.radius = this.radiusBefore = Infinity;
  }

  // ahead초 뒤의 각도. 궤적을 미리 그릴 때 쓴다
  angleIn(ahead) {
    return ahead > 0 && this.path ? this.path(ahead) : this.angle;
  }

  get start() {
    return this.angle - this.length / 2 / this.radius;
  }

  get end() {
    return this.angle + this.length / 2 / this.radius;
  }

  // 중력건에 잡히는지. 떨어지는 발판, 고리 뒤쪽의 파편, 흩어진 쓰레기만 빼고 모두 잡힌다
  get grabbable() {
    return this.collapsing === 0 && !this.behind && !this.loose;
  }

  get movable() {
    return this.weight !== 'fixed';
  }

  // 여기서 뛸 때의 점프 힘(배율). 가벼운 조각은 밀려나느라 힘을 덜 받쳐 준다
  get thrust() {
    return this.weight === 'light' ? this.byMass(CHIP_THRUST) : 1;
  }

  byMass(values) {
    return values[Math.min(this.mass, values.length) - 1];
  }

  // 주인공이 내려앉았을 때
  landedOn() {
    this.kick(this.byMass(CHIP_KICK) * LANDING_SHARE);
  }

  // 주인공이 박차고 뛰어올랐을 때
  jumpedOff() {
    this.kick(this.byMass(CHIP_KICK));
    this.sinking = this.weight === 'light' && reaction.mode === 'drift';
  }

  // 블랙홀 쪽으로 밀린다.
  kick(speed) {
    if (this.weight !== 'light') return;
    if (reaction.mode === 'bounce') this.rest ??= this.radius;
    this.speedOut -= speed;
  }

  // 이번 스텝에 이 각도로 옮겨 간다(중력파). 위에 선 주인공도 함께 간다.
  moveTo(angle) {
    if (this.radius === Infinity || this.collapsing > 0) return;
    this.moved.angle = angle - this.angle;
    this.angle = angle;
  }

  // ridden: 주인공이 위에 서 있는지
  step(dt, ridden) {
    if (this.radius === Infinity) return;
    if (this.collapsing > 0) {
      this.fall(dt);
      return;
    }
    if (!this.movable) return;
    if (this.held || ridden) this.sinking = false;
    if (this.held) {
      this.rest = null;
      this.touched = true;
    }
    if (!this.held) this.slowDown(dt);
    this.held = false;

    const { angle, radius } = this;
    this.radiusBefore = radius;
    this.angle += (this.speedAround * dt) / radius;
    this.radius = Math.min(Math.max(radius + this.speedOut * dt, LOWEST), HIGHEST);
    this.moved.angle = this.angle - angle;
    this.moved.radius = this.radius - radius;
  }

  fall(dt) {
    this.collapsing += COLLAPSE_PULL * dt;
    this.radiusBefore = this.radius;
    this.radius -= this.collapsing * dt;
    this.moved.radius = this.radius - this.radiusBefore;
    this.moved.angle = 0;
    if (this.radius <= SWALLOWED) this.vanish();
  }

  slowDown(dt) {
    this.speedAround *= Math.exp(-DRAG * dt);
    this.speedOut *= Math.exp(-(this.sinking ? SINK_DRAG : DRAG) * dt);
    if (this.rest !== null) this.speedOut += (this.rest - this.radius) * DIP_SPRING * dt;
  }
}
