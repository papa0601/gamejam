import { LIMITS } from './tuning.js';

// 중력건의 방향별 출력. 블랙홀에 가까울수록 위(블랙홀 반대쪽)로 끌어올리는 힘이 먼저 약해진다.
// 속도와 힘은 { around, out }(px/s)로 나타낸다. around는 오른쪽이 +, out은 위가 +다.
// Phaser도 게임의 다른 코드도 쓰지 않는다.

// 높이(블랙홀 중심에서 몸 중심까지, px)에서의 출력 { up, side, down }(0~1). 표 사이의 높이는 양옆 값을 섞는다.
export function limitsAt(height) {
  const above = LIMITS.findIndex((row) => row.height >= height);
  if (above === 0) return LIMITS[0];
  if (above === -1) return LIMITS.at(-1);
  const [from, to] = [LIMITS[above - 1], LIMITS[above]];
  const t = (height - from.height) / (to.height - from.height);
  const mix = (key) => from[key] + (to[key] - from[key]) * t;
  return { up: mix('up'), side: mix('side'), down: mix('down') };
}

// 방향별 배율을 곱한다.
export function limit({ around, out }, limits) {
  return { around: around * limits.side, out: out * (out > 0 ? limits.up : limits.down) };
}

// vector 방향으로 쓰는 힘이 제 힘의 몇 배인지(0~1)
export function strengthToward(vector, limits) {
  const size = Math.hypot(vector.around, vector.out);
  if (size === 0) return 1;
  const { around, out } = limit(vector, limits);
  return Math.hypot(around, out) / size;
}

// 속도 now를 goal 쪽으로 최대 change(px/s)만큼 바꾼 새 속도. 바꾸는 힘에 방향별 출력을 곱한다.
// 이미 goal 쪽으로 goal보다 빠르게 가는 중이면 그 방향의 출력만큼만 붙잡는다.
// 그래서 블랙홀 가까이에서 위의 발판을 당겨도 펜로즈로 솟는 기세가 거의 꺾이지 않는다.
export function accelerate(now, goal, change, limits) {
  const factor = { around: limits.side, out: goal.out > 0 ? limits.up : limits.down };
  const aim = (key) => {
    const [speed, wanted] = [now[key], goal[key]];
    const ahead = Math.sign(speed) === Math.sign(wanted) && Math.abs(speed) > Math.abs(wanted);
    return ahead ? speed + (wanted - speed) * factor[key] : wanted;
  };
  const dx = aim('around') - now.around;
  const dy = aim('out') - now.out;
  const t = Math.min(1, change / (Math.hypot(dx, dy) || 1));
  const step = limit({ around: dx * t, out: dy * t }, limits);
  return { around: now.around + step.around, out: now.out + step.out };
}
