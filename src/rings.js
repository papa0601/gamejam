const RAD = Math.PI / 180;

// 블랙홀을 감싼 고리 발판. 안쪽 고리에서 바깥 고리로 건너뛰며 탈출한다.
// radius = 블랙홀 중심에서 발판 윗면까지(px).
// arcs = [시작, 끝] 각도(도). 0이 출발 지점이고 오른쪽으로 걸을수록 커진다.
export const RINGS = [
  // 가장 안쪽: 틈만 조심하면 한 바퀴를 돌 수 있다.
  { radius: 400, arcs: [[-35, 25], [45, 100], [122, 190], [212, 305]] },
  { radius: 465, arcs: [[60, 90], [150, 185], [250, 280]] },
  { radius: 530, arcs: [[95, 125], [190, 225], [285, 320]] },
  { radius: 600, arcs: [[130, 160], [230, 255], [325, 355]] },
  { radius: 675, arcs: [[165, 190], [262, 285], [0, 25]] },
  { radius: 755, arcs: [[195, 225], [290, 315], [30, 60]] },
];

export const ESCAPE_RADIUS = 820; // 발이 여기까지 올라가면 탈출


export const PLATFORMS = RINGS.flatMap(({ radius, arcs }) =>
  arcs.map(([start, end]) => ({ radius, start: start * RAD, end: end * RAD })),
);

// 부스터에 쓰는 잔해가 떠 있는 곳: [각도(도), 고리 번호(0이 가장 안쪽), 무거운지]
export const DEBRIS_SPOTS = [
  [15, 0, false],
  [82, 0, true],
  [145, 0, false],
  [240, 0, true],
  [205, 2, false],
  [302, 2, true],
  [145, 3, true],
  [340, 3, false],
  [12, 4, false],
  [274, 4, true],
].map(([degrees, ring, heavy]) => ({ angle: degrees * RAD, radius: RINGS[ring].radius, heavy }));

// 폭이 halfWidth × 2인 몸이 angle 위치에서 발판 위에 걸치는지
export function isOver(platform, angle, halfWidth) {
  const middle = (platform.start + platform.end) / 2;
  const offset = angle - middle;
  const wrapped = Math.atan2(Math.sin(offset), Math.cos(offset));
  return Math.abs(wrapped) <= (platform.end - platform.start) / 2 + halfWidth / platform.radius;
}
