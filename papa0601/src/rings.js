import { Platform } from './Platform.js';

const RAD = Math.PI / 180;

// 오프닝 구간의 발판. 블랙홀을 오른쪽으로 돌며 한 단씩 높아지고, 발판 사이는 모두 다이빙 통로다.
// 걸어서 점프하는 것만으로는 다음 발판에 닿지 않는다. 발판이 넓은 것은 오른쪽을 끝까지 누르고 뛰어도,
// 중간에 멈췄다 튀어도 닿게 하려는 것이다.
// 높이에 따라 주로 쓰는 도구가 바뀐다(중력건의 방향별 출력은 gravitygun/tuning.js의 LIMITS).
//   낮은 고리(750 아래, 저궤도): 움직이지 않는 넓은 발판과 잔해. 중력건으로는 위로 거의 못 올라가서 펜로즈로 오른다
//   beyond → blockA(중궤도): 첫 중력건 사용. 잔해를 들고 깊이 떨어졌다가 솟으면 궤적이 blockA 왼쪽 끝에 조금 못 미친다.
//     짧게 옆으로 당겨 내려앉는다. 펜로즈를 잘 쓸수록 덜 당겨도 된다
//   그 위(고궤도): 중력이 약해 오래 떠 있다. 위로 갈수록 사이가 넓고 가벼운 발판이 많다
// 위쪽에서 떨어지면 한 바퀴 아래의 낮은 고리에 내려앉아 다시 올라올 수 있다.
// radius = 블랙홀 중심에서 발판 윗면까지(px), arc = [시작, 끝] 각도(도). 0이 출발 지점이고 한 바퀴를 넘으면 360보다 커진다.
// weight = 'light' | 'heavy', 없으면 움직이지 않는 발판
const MAP = {
  wreck: { radius: 400, arc: [-13, 13] }, // 눈을 뜨는 시설 조각. 블랙홀로 가라앉는다
  first: { radius: 460, arc: [46, 77] },
  second: { radius: 540, arc: [110, 143] },
  third: { radius: 610, arc: [181, 215] }, // 여기서 길이 끊긴다
  beyond: { radius: 900, arc: [300, 318] }, // 중력건을 얻고서야 닿는 곳
  blockA: { radius: 880, arc: [387, 403], weight: 'heavy' }, // 펜로즈만으로는 왼쪽 끝에 30~150px 못 미친다
  raftA: { radius: 1060, arc: [428.5, 433.6], weight: 'light' },
  blockB: { radius: 1120, arc: [446, 459.3], weight: 'heavy' },
  raftB: { radius: 1200, arc: [488, 492.5], weight: 'light' },
  raftC: { radius: 1260, arc: [510, 514.3], weight: 'light' },
  raftD: { radius: 1200, arc: [532, 536.5], weight: 'light' },
  blockC: { radius: 1320, arc: [566, 577.3], weight: 'heavy' },
  raftE: { radius: 1380, arc: [604, 607.9], weight: 'light' },
  raftF: { radius: 1440, arc: [625, 628.7], weight: 'light' },
  blockD: { radius: 1500, arc: [660, 670], weight: 'heavy' },
};

// 부스터에 쓰는 잔해: 각도(도), 높이의 기준이 되는 발판 높이, 무거운지
const DEBRIS = [
  { degrees: 19, radius: 400 }, // 가장자리 밖에 떠 있어서, 잡으려고 뛰면 그대로 첫 다이빙이 된다
  { degrees: 74, radius: 460 },
  { degrees: 140, radius: 540 },
  { degrees: 212, radius: 610 },
  { degrees: 317, radius: 900 },
];

// 중력건이 떠 있는 곳. 세 번째 발판에서 앞으로 뛰어내려 솟을 때 지나는 길 옆이고,
// 가까이 지나가면 끌려온다. radius = 중심에서 총까지(px)
export const GUN_SPOT = { angle: 260 * RAD, radius: 725 };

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
