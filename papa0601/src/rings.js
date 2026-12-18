import { Platform } from './Platform.js';

const RAD = Math.PI / 180;

// 오프닝 구간의 발판. 블랙홀을 오른쪽으로 돌며 한 단씩 높아지고, 발판 사이는 모두 다이빙 통로다.
// 걸어서 점프하는 것만으로는 다음 발판에 닿지 않는다. 발판이 넓은 것은 오른쪽을 끝까지 누르고 뛰어도,
// 중간에 멈췄다 튀어도 닿게 하려는 것이다.
// beyond부터는 중력건 연습 구간이다. 가벼운 발판은 끌어와 밟고, 무거운 발판에는 공중에서 끌려간다.
// radius = 블랙홀 중심에서 발판 윗면까지(px), arc = [시작, 끝] 각도(도). 0이 출발 지점이고 한 바퀴를 넘으면 360보다 커진다.
// weight = 'light' | 'heavy', 없으면 움직이지 않는 발판
const MAP = {
  wreck: { radius: 400, arc: [-13, 13] }, // 눈을 뜨는 시설 조각. 블랙홀로 가라앉는다
  first: { radius: 460, arc: [46, 77] },
  second: { radius: 540, arc: [110, 143] },
  third: { radius: 610, arc: [181, 215] }, // 여기서 길이 끊긴다
  beyond: { radius: 900, arc: [300, 318] }, // 그래플링 훅으로만 닿는 곳
  raftA: { radius: 985, arc: [341, 347], weight: 'light' },
  blockA: { radius: 930, arc: [364, 378], weight: 'heavy' },
  raftB: { radius: 850, arc: [394, 400], weight: 'light' },
  raftC: { radius: 1010, arc: [402, 408], weight: 'light' },
  blockB: { radius: 960, arc: [422, 438], weight: 'heavy' },
};

// 부스터에 쓰는 잔해: 각도(도), 높이의 기준이 되는 발판 높이, 무거운지
const DEBRIS = [
  { degrees: 19, radius: 400 }, // 가장자리 밖에 떠 있어서, 잡으려고 뛰면 그대로 첫 다이빙이 된다
  { degrees: 74, radius: 460 },
  { degrees: 140, radius: 540 },
  { degrees: 212, radius: 610 },
];

// 그래플링 훅이 떠 있는 곳. 세 번째 발판에서 앞으로 뛰어내려 솟을 때 지나는 길 옆이고,
// 가까이 지나가면 훅이 끌려온다. radius = 중심에서 훅까지(px)
export const HOOK_SPOT = { angle: 260 * RAD, radius: 725 };

export const PLATFORMS = Object.entries(MAP).map(
  ([name, { radius, arc, weight }]) => new Platform({ name, radius, weight, arc: arc.map((degrees) => degrees * RAD) }),
);

export const findPlatform = (name) => PLATFORMS.find((platform) => platform.name === name);

export const DEBRIS_SPOTS = DEBRIS.map(({ degrees, radius, heavy = false }) => ({
  angle: degrees * RAD,
  radius,
  heavy,
}));

// 폭이 halfWidth × 2인 몸이 angle 위치에서 발판 위에 걸치는지
export function isOver(platform, angle, halfWidth) {
  const offset = angle - platform.angle;
  const wrapped = Math.atan2(Math.sin(offset), Math.cos(offset));
  return Math.abs(wrapped) <= (platform.length / 2 + halfWidth) / platform.radius;
}
