// 펜로즈 부스터의 규칙(순수 계산). Phaser도 게임의 다른 코드도 쓰지 않는다.
// 거리는 모두 블랙홀 기준이다: distance = 중심에서 몸 중심까지, gap = 표면까지 남은 거리(px).
import {
  CLOSENESS_CURVE, CRAWL_SPEED, DANGER_GAP, ERGO_WIDTH, FULL_DROP, FULL_REACH, MAX_LIFT,
  RELEASE_STEPS, SLOWEST_GAP, SLOW_GAP, WEAK_REACH,
} from './tuning.js';

const clamp01 = (value) => Math.max(0, Math.min(1, value));
export const lerp = (from, to, t) => (to - from) * t + from;
const smoothStep = (value, from, to) => {
  const t = clamp01((value - from) / (to - from));
  return t * t * (3 - 2 * t);
};

// 블랙홀과의 가까움. 0(에르고스피어 가장자리) ~ 1(블랙홀 표면)
export const closeness = (distance, holeSize) => clamp01(1 - (distance - holeSize) / ERGO_WIDTH);

// 지금 누르면 나올 부스트의 세기(0~1). drop = 이번 낙하에서 떨어진 높이(px)
export const boostPower = (drop, near) => clamp01(drop / FULL_DROP) * near ** CLOSENESS_CURVE;

// 튀어 오를 정점의 목표 거리(px). FULL_DROP보다 높은 데서 떨어지면 그만큼 FULL_REACH보다 더 높이 튄다.
export const boostReach = (drop, near, distance, holeSize) => {
  const lift = Math.max(0, Math.min(drop / FULL_DROP, MAX_LIFT)) * near ** CLOSENESS_CURVE;
  return Math.max(holeSize + lerp(WEAK_REACH, FULL_REACH, lift), distance + 40);
};

// 잔해와 띠가 달아오르는 정도(0~1). 높은 데서 떨어질수록 더 뜨겁다.
export const boostHeat = (drop, near) => near * (0.55 + 0.45 * clamp01(drop / FULL_DROP));

// 삼켜지기 직전의 위험 신호(0~1)
export const dangerLevel = (gap) => clamp01(1 - gap / DANGER_GAP);

// 다이빙 슬로우. 물리 스텝마다 dive나 release 중 하나를 부르고, 다음 스텝의 시간에 scale을 곱한다.
export class DiveTime {
  constructor() {
    this.reset();
  }

  reset() {
    this.scale = 1; // 지금 게임 시간의 빠르기
    this.slowedTo = 1; // 마지막 다이빙에서 느려진 정도
    this.released = 0; // 슬로우가 풀리기 시작하고 지난 스텝
  }

  dive(gap, fallSpeed) {
    const slowest = Math.min(1, CRAWL_SPEED / fallSpeed);
    this.scale = lerp(1, slowest, 1 - smoothStep(gap, SLOWEST_GAP, SLOW_GAP));
    this.slowedTo = this.scale;
    this.released = 0;
  }

  release() {
    this.released += 1;
    this.scale = this.scaleAfter(0);
  }

  // 지금 쏘면 steps 스텝 뒤에 시간이 흐를 빠르기
  scaleAfter(steps) {
    return lerp(this.slowedTo, 1, smoothStep(this.released + steps, 0, RELEASE_STEPS));
  }
}
