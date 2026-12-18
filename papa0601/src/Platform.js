// 발판 하나. 무게에 따라 중력건에 끌려오는 정도가 다르다.
//   fixed = 움직이지 않음, heavy = 거의 꿈쩍하지 않음, light = 쉽게 끌려옴
// 위치는 가운데 angle(rad)과 radius(중심에서 윗면까지, px). 높이가 바뀌어도 길이(px)는 그대로다.
// 한번 움직인 발판은 그 자리에 남고, 죽어서 다시 시작할 때 처음 자리로 돌아간다.

const JUMP_KICK = 80; // 가벼운 발판에서 뛰면 그 반작용으로 발판이 블랙홀 쪽으로 밀리는 세기(px/s). 점프 높이는 그대로다
const LANDING_SHARE = 0.7; // 내려앉을 때는 뛸 때의 이만큼만 밀린다
const SINK_DRAG = 1; // 뛰고 난 발판이 가라앉다 멈추는 정도. 작을수록 오래 가라앉는다
const DRAG = 3.2; // 손을 떼면 멈추는 정도. 클수록 금방 선다
const DIP_SPRING = 60; // 출렁이는 방식에서 다시 떠오르는 힘
const LOWEST = 480; // 발판이 있을 수 있는 높이의 범위(px)
const HIGHEST = 1900;

// 반작용 방식: 'drift' = 실제로 밀려 가라앉음, 'bounce' = 출렁였다 제자리로 돌아옴(비교용, ReactionToggle.js)
export const reaction = { mode: 'drift' };

export class Platform {
  // arc = [시작, 끝] 각도(rad)
  constructor({ name, radius, arc, weight = 'fixed' }) {
    this.name = name;
    this.weight = weight;
    this.length = (arc[1] - arc[0]) * radius;
    this.home = { angle: (arc[0] + arc[1]) / 2, radius };
    this.reset();
  }

  reset() {
    Object.assign(this, this.home);
    this.radiusBefore = this.radius; // 이번 스텝에 움직이기 전의 높이
    this.moved = { angle: 0, radius: 0 }; // 이번 스텝에 움직인 만큼
    this.speedAround = 0; // px/s, 오른쪽이 +
    this.speedOut = 0; // px/s, 블랙홀 반대쪽이 +
    this.held = false; // 이번 스텝에 중력건이 붙잡고 있는지
    this.rest = null; // 출렁이는 동안 되돌아올 높이
    this.sinking = false; // 뛰고 난 반작용으로 가라앉는 중인지
  }

  get start() {
    return this.angle - this.length / 2 / this.radius;
  }

  get end() {
    return this.angle + this.length / 2 / this.radius;
  }

  get movable() {
    return this.weight !== 'fixed';
  }

  // 속도를 (around, out) 쪽으로 최대 change(px/s)만큼 바꾼다.
  steer(around, out, change) {
    const dx = around - this.speedAround;
    const dy = out - this.speedOut;
    const t = Math.min(1, change / (Math.hypot(dx, dy) || 1));
    this.speedAround += dx * t;
    this.speedOut += dy * t;
  }

  // 주인공이 내려앉았을 때
  landedOn() {
    this.kick(JUMP_KICK * LANDING_SHARE);
  }

  // 주인공이 박차고 뛰어올랐을 때
  jumpedOff() {
    this.kick(JUMP_KICK);
    this.sinking = this.weight === 'light' && reaction.mode === 'drift';
  }

  // 블랙홀 쪽으로 밀린다.
  kick(speed) {
    if (this.weight !== 'light') return;
    if (reaction.mode === 'bounce') this.rest ??= this.radius;
    this.speedOut -= speed;
  }

  // ridden: 주인공이 위에 서 있는지
  step(dt, ridden) {
    if (!this.movable) return;
    if (this.held || ridden) this.sinking = false;
    if (this.held) this.rest = null;
    else this.slowDown(dt);
    this.held = false;

    const { angle, radius } = this;
    this.radiusBefore = radius;
    this.angle += (this.speedAround * dt) / radius;
    this.radius = Math.min(Math.max(radius + this.speedOut * dt, LOWEST), HIGHEST);
    this.moved.angle = this.angle - angle;
    this.moved.radius = this.radius - radius;
  }

  slowDown(dt) {
    this.speedAround *= Math.exp(-DRAG * dt);
    this.speedOut *= Math.exp(-(this.sinking ? SINK_DRAG : DRAG) * dt);
    if (this.rest !== null) this.speedOut += (this.rest - this.radius) * DIP_SPRING * dt;
  }
}
