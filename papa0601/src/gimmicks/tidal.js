import { STRETCH_CURVE, STRETCH_EXTRA, STRETCH_START } from './tuning.js';

// 조석 늘어남의 배율(1 = 그대로). gap = 블랙홀 표면까지의 거리(px)
export function tidalStretch(gap) {
  const near = Math.max(0, Math.min(1, 1 - gap / STRETCH_START));
  return 1 + STRETCH_EXTRA * near ** STRETCH_CURVE;
}

// 길어진 만큼 가늘어지는 배율
export const tidalWidth = (stretch) => stretch ** -0.42;
