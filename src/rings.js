const RAD = Math.PI / 180;

// 블랙홀을 감싼 발판. 가장 안쪽 고리의 틈 여섯 개는 위가 뻥 뚫린 다이빙 통로다.
// 발판은 통로 사이에만 있어서, 뛰어내리고 튀어 오를 때마다 블랙홀을 돌며 한 단씩 올라간다.
//   디딤판 → (통로) → 다이빙대 → (통로) → 꼭대기 → (통로) → 탈출
// radius = 블랙홀 중심에서 발판 윗면까지(px).
// arcs = [시작, 끝] 각도(도). 0이 출발 지점이고 오른쪽으로 걸을수록 커진다.
export const RINGS = [
  // 가장 안쪽: 틈만 조심하면 한 바퀴를 돌 수 있다.
  { radius: 400, arcs: [[-19, 19], [41, 79], [101, 139], [161, 199], [221, 259], [281, 319]] },
  { radius: 465, arcs: [[51, 69], [231, 249]] }, // 디딤판: 점프로 올라간다
  { radius: 590, arcs: [[111, 129], [291, 309]] }, // 다이빙대
  { radius: 720, arcs: [[172, 188], [352, 368]] }, // 꼭대기
];

export const ESCAPE_RADIUS = 1016; // 몸 중심이 여기까지 올라가면 탈출. 꼭대기에서 잔해를 밀어 뛰는 것만으로는 닿지 않는 높이

export const PLATFORMS = RINGS.flatMap(({ radius, arcs }) =>
  arcs.map(([start, end]) => ({ radius, start: start * RAD, end: end * RAD })),
);

// 부스터에 쓰는 잔해가 떠 있는 곳: [각도(도), 고리 번호(0이 가장 안쪽), 무거운지]
export const DEBRIS_SPOTS = [
  [12, 0, false],
  [120, 0, true], // 무거운 잔해를 밀면 바로 위 다이빙대까지 닿는 지름길
  [192, 0, false],
  [300, 0, true],
  [60, 1, false],
  [240, 1, false],
  [120, 2, false],
  [300, 2, false],
  [180, 3, false],
  [0, 3, false],
].map(([degrees, ring, heavy]) => ({ angle: degrees * RAD, radius: RINGS[ring].radius, heavy }));

// 폭이 halfWidth × 2인 몸이 angle 위치에서 발판 위에 걸치는지
export function isOver(platform, angle, halfWidth) {
  const middle = (platform.start + platform.end) / 2;
  const offset = angle - middle;
  const wrapped = Math.atan2(Math.sin(offset), Math.cos(offset));
  return Math.abs(wrapped) <= (platform.end - platform.start) / 2 + halfWidth / platform.radius;
}
