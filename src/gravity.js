// 픽셀 단위에서 체감되는 세기로 맞추는 배율. 전체 끌림은 이 값으로 튜닝한다.
export const PULL_SCALE = 1_700_000;

// 끌림 = 블랙홀 크기 ÷ 거리² (× 배율). 블랙홀 중심을 향하는 가속도(px/s²).
export function blackHolePull(size, distance) {
  return (PULL_SCALE * size) / distance ** 2;
}
