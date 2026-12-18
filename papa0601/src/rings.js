import { Platform } from './Platform.js';

const RAD = Math.PI / 180;

// 오프닝 구간의 발판. 블랙홀을 오른쪽으로 돌며 한 단씩 높아지고, 발판 사이는 모두 다이빙 통로다.
// 걸어서 점프하는 것만으로는 다음 발판에 닿지 않는다. 발판이 넓은 것은 오른쪽을 끝까지 누르고 뛰어도,
// 중간에 멈췄다 튀어도 닿게 하려는 것이다.
// 높이에 따라 주로 쓰는 도구가 바뀐다(중력건의 방향별 출력은 gravitygun/tuning.js의 LIMITS).
//   낮은 고리(750 아래, 저궤도): 움직이지 않는 넓은 발판과 잔해. 중력건으로는 위로 거의 못 올라가서 펜로즈로 오른다
//   third → beyond: 첫 중력건 사용. 펜로즈로 솟은 궤적이 beyond에 살짝 못 미치고, 도중에 얻은 총으로 짧게 옆으로 당겨 내려앉는다
//   beyond → blockA(중궤도): 펜로즈로 솟고 중력건으로 착지를 맞춘다. 펜로즈를 잘 쓸수록 덜 당겨도 된다
//   blockA → shelter → blockB: 일부러 아래로 내려가 낮은 쉘터를 웅크려 지난다. 눌렸다 튀어 오른 높이로 깊이 다이빙해 펜로즈로 솟는다(gimmicks/Shelter.js)
//   그 위: 무거운 발판(block)마다 잔해가 있다. 깊이 떨어져 펜로즈로 솟으며 총을 채우고, 그 에너지로 다음 block까지 날아간다.
//     잘 튀면 다음 block에 바로 닿고, 모자라면 중간의 가벼운 발판(raft)을 발밑으로 불러 한 번 더 뛴다
// 총을 얻은 뒤로 지나온 발판은 무너진다(opening/Opening.js). 그래서 한 바퀴 넘게 돌아도 다이빙할 길이 비어 있다.
// radius = 블랙홀 중심에서 발판 윗면까지(px), arc = [시작, 끝] 각도(도). 0이 출발 지점이고 한 바퀴를 넘으면 360보다 커진다.
// weight = 'light' | 'heavy', 없으면 움직이지 않는 발판
const MAP = {
  wreck: { radius: 400, arc: [-13, 13] }, // 눈을 뜨는 시설 조각. 블랙홀로 가라앉는다
  first: { radius: 460, arc: [46, 77] },
  second: { radius: 540, arc: [110, 143] },
  third: { radius: 610, arc: [181, 215] }, // 여기서 길이 끊긴다
  beyond: { radius: 780, arc: [287, 304.5] }, // 총 없이는 왼쪽 끝에 살짝 못 미친다(완벽하게 튀면 겨우 걸친다). 중력건을 얻자마자 짧게 옆으로 당겨 내려앉는다
  blockA: { radius: 830, arc: [364, 388.5], weight: 'heavy' }, // 넓어서 어떻게 떨어졌다 솟아도 중력건으로 닿는다
  shelter: { radius: 540, arc: [402, 438] }, // 올라서 있는 동안 가라앉는다
  shelterRoof: { radius: 602, arc: [412.6, 431.7], roof: true }, // 터널(gimmicks/tuning.js의 SHELTER_TUBE) 위
  blockB: { radius: 1000, arc: [500, 520.4], weight: 'heavy' },
  raftB: { radius: 1090, arc: [559, 563.5], weight: 'light' },
  raftC: { radius: 1130, arc: [581, 585.4], weight: 'light' },
  blockC: { radius: 1170, arc: [599, 616.4], weight: 'heavy' }, // 잔해가 없다. 여기서부터는 중력파를 보고 뛰어 건넌다
  waveA: { radius: 1190, arc: [637, 646.6] }, // 중력파에 실려 오른쪽으로 밀렸다 돌아온다(gimmicks/GravityWave.js)
  waveB: { radius: 1210, arc: [667, 676.5] },
  blockD: { radius: 1230, arc: [708.5, 725], weight: 'heavy' }, // 밟으면 블랙홀이 부풀어 쫓아온다(chase/Chase.js)
  blockE: { radius: 1400, arc: [769.5, 784], weight: 'heavy' },
  blockF: { radius: 1580, arc: [826.5, 839], weight: 'heavy' },
  blockG: { radius: 1760, arc: [877.5, 888.7], weight: 'heavy' },
  // 갈림길: blockG에서 세 출구로 갈라진다(chase/endings.js)
  exitBehind: { radius: 1940, arc: [835.7, 843.7] }, // 왼쪽으로 다이빙
  exitHome: { radius: 2200, arc: [903, 909] }, // 위. 깊이 떨어져 높이 솟아야 닿는다
  exitAhead: { radius: 1940, arc: [922.5, 930.5] }, // 오른쪽으로 다이빙
};

// 부스터에 쓰는 잔해: 각도(도), 높이의 기준이 되는 발판 높이, 무거운지
const DEBRIS = [
  { degrees: 19, radius: 400 }, // 가장자리 밖에 떠 있어서, 잡으려고 뛰면 그대로 첫 다이빙이 된다
  { degrees: 74, radius: 460 },
  { degrees: 140, radius: 540 },
  { degrees: 212, radius: 610 },
  { degrees: 303.4, radius: 780 },
  { degrees: 434.8, radius: 580 }, // 쉘터에서 튀어 오르는 길
  { degrees: 519.4, radius: 1000 },
  { degrees: 724.2, radius: 1230 },
  { degrees: 783.2, radius: 1400 },
  { degrees: 838.3, radius: 1580 },
  { degrees: 888.1, radius: 1760 },
  { degrees: 878.1, radius: 1760 }, // 왼쪽 출구로 가는 길
];

// 중력건이 떠 있는 곳. 세 번째 발판에서 앞으로 뛰어내려 솟을 때 지나는 길 옆이고,
// 가까이 지나가면 끌려온다. radius = 중심에서 총까지(px)
export const GUN_SPOT = { angle: 260 * RAD, radius: 725 };

export const PLATFORMS = Object.entries(MAP).map(
  ([name, { radius, arc, weight, roof }]) => new Platform({ name, radius, weight, roof, arc: arc.map((degrees) => degrees * RAD) }),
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
