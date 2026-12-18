// 픽셀 단위에서 체감되는 세기로 맞추는 배율. 전체 끌림은 이 값으로 튜닝한다.
export const PULL_SCALE = 1_700_000;

// 끌림 = 블랙홀 크기 ÷ 거리² (× 배율). 블랙홀 중심을 향하는 가속도(px/s²).
export function blackHolePull(size, distance) {
  return (PULL_SCALE * size) / distance ** 2;
}

// from에서 쏘아 올려 정점이 to가 되는 속도(px/s). 둘 다 중심까지의 거리.
export function speedToReach(size, from, to) {
  return Math.sqrt(2 * PULL_SCALE * size * (1 / from - 1 / to));
}
