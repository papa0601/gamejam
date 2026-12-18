import { Platform } from './Platform.js';
import { SHELTER_ROOF, SHELTER_TUBE } from './gimmicks/tuning.js';

const RAD = Math.PI / 180;

// 맵. 블랙홀을 오른쪽으로 여러 바퀴 돌며 높아진다. 위에서부터 지나가는 순서다.
//   radius = 블랙홀 중심에서 발판 윗면까지(px)
//   after = 앞 발판의 오른쪽 끝에서 이 발판의 왼쪽 끝까지(도), width = 발판의 폭(도)
//   aside = 길옆 발판. 다음 발판의 after는 이 발판을 건너뛰고 잰다
//   weight = 'light' | 'heavy', 없으면 움직이지 않는 발판
//   debris = 잔해가 떠 있는 곳. 발판 오른쪽 끝에서 잰 각도(도) 목록. 없으면 여기서는 펜로즈를 쓸 수 없다
//   passing = 밟아도 다시 시작할 곳이 되지 않는 발판
//   wave = 중력파에 밀리는 발판(gimmicks/GravityWave.js)
//   shelter = 낮은 터널이 놓인 발판. 잔해는 튀어 오르는 길에 저절로 놓인다. sink = 올라서 있는 동안 가라앉는 빠르기(px/s)(gimmicks/Shelter.js)
//   fork = 이 발판에 서야 나타나는 출구(chase/endings.js)
// 높이에 따라 주로 쓰는 도구가 바뀐다(중력건의 방향별 출력은 gravitygun/tuning.js의 LIMITS).
// 총을 얻은 뒤로 지나온 발판은 무너진다(opening/Opening.js). 그래서 한 바퀴 넘게 돌아도 다이빙할 길이 비어 있다.
const ROUTE = [
  // 1. 펜로즈: 걸어서 점프하는 것만으로는 다음 발판에 닿지 않는다
  { name: 'wreck', radius: 400, after: 0, width: 26, debris: [6] }, // 눈을 뜨는 시설 조각. 블랙홀로 가라앉는다
  { name: 'first', radius: 460, after: 33, width: 31, debris: [-3] },
  { name: 'second', radius: 540, after: 33, width: 30, debris: [-3] },
  { name: 'third', radius: 610, after: 41, width: 31, debris: [-3] }, // 여기서 길이 끊긴다. 솟는 길에 중력건이 떠 있다(GUN_SPOT)
  { name: 'beyond', radius: 780, after: 72, width: 17.5, debris: [-1.1] }, // 총 없이는 왼쪽 끝에 살짝 못 미친다
  { name: 'blockA', radius: 830, after: 59.5, width: 22, weight: 'heavy' },

  // 2. 쉘터. 배우기: 가라앉지 않고, 튀어 오르면 넓은 발판에 내려앉는다
  { name: 'shelterA', radius: 540, after: 13.5, width: 36, shelter: { sink: 0 } },
  { name: 'landing', radius: 530, after: 2, width: 48, debris: [-3] },
  //    시험: 가라앉는 쉘터에서 튀어 오른 높이로 다이빙해야 다음 발판에 닿는다
  { name: 'shelterB', radius: 590, after: 31, width: 42, shelter: { sink: 16 } },
  { name: 'blockB', radius: 1000, after: 60, width: 18, weight: 'heavy' },
  //    조합: 더 빨리 가라앉고, 다음 발판은 더 좁다. 그 뒤로는 가벼운 발판을 불러 가며 건넌다
  { name: 'shelterC', radius: 560, after: 13.5, width: 34, shelter: { sink: 26 } },
  { name: 'blockS', radius: 1030, after: 62, width: 14, weight: 'heavy', debris: [-1] },
  { name: 'raftA', radius: 1100, after: 38, width: 4.5, weight: 'light' },
  { name: 'raftB', radius: 1140, after: 17, width: 4.5, weight: 'light' },

  // 3. 중력파. 배우기: 아래에 그물 발판이 있어 떨어져도 다시 올라온다
  { name: 'blockC', radius: 1170, after: 13, width: 17.4, weight: 'heavy' },
  { name: 'waveA', radius: 1190, after: 22, width: 13, wave: true },
  { name: 'netA', radius: 1095, after: -37, width: 49, aside: true, passing: true },
  { name: 'netB', radius: 1050, after: 17, width: 14, aside: true, passing: true }, // blockW까지는 뛰어도 닿지 않는 높이
  //    시험: 그물이 없고, 떨어지면 처음 발판부터 다시 건넌다
  { name: 'blockW', radius: 1200, after: 33, width: 14, weight: 'heavy' },
  { name: 'waveB', radius: 1215, after: 21.5, width: 10, wave: true, passing: true },
  { name: 'waveC', radius: 1230, after: 22, width: 9, wave: true, passing: true },
  { name: 'waveD', radius: 1245, after: 22, width: 9, wave: true, passing: true },
  { name: 'blockX', radius: 1250, after: 34, width: 14, weight: 'heavy', debris: [-1] },
  //    조합: 펜로즈로 솟아 움직이는 발판을 중력건으로 잡는다
  { name: 'waveE', radius: 1270, after: 59, width: 12, wave: true, passing: true },
  { name: 'waveF', radius: 1280, after: 21.5, width: 9.5, wave: true, passing: true },

  // 4. 추격. 배우기: 경고 뒤에 블랙홀이 부풀고, 천천히 쫓아온다(chase/tuning.js의 STAGES)
  { name: 'blockD', radius: 1290, after: 33, width: 15, weight: 'heavy', debris: [-0.9] },
  { name: 'blockE', radius: 1390, after: 46, width: 13, weight: 'heavy', debris: [-0.8] },
  //    시험: 빨라진다
  { name: 'blockF', radius: 1510, after: 44, width: 11.5, weight: 'heavy', debris: [-0.7] },
  { name: 'blockG', radius: 1670, after: 41, width: 10, weight: 'heavy', debris: [-0.6] },
  { name: 'blockH', radius: 1830, after: 37, width: 9, weight: 'heavy' },
  //    조합: 쫓기면서 중력파를 건너고, 쉘터를 지나 다이빙한다
  { name: 'waveG', radius: 1840, after: 8.5, width: 7, wave: true, passing: true },
  { name: 'blockI', radius: 1850, after: 17, width: 9, weight: 'heavy' },
  { name: 'shelterD', radius: 1740, after: 4, width: 13, shelter: { sink: 0 } },
  { name: 'blockJ', radius: 2000, after: 36, width: 10, weight: 'heavy', debris: [-0.6, -9.4] },

  // 5. 갈림길: blockJ에서 세 출구로 갈라진다
  { name: 'exitBehind', radius: 2180, after: -50, width: 7.2, aside: true, fork: 'blockJ' }, // 왼쪽으로 다이빙
  { name: 'exitHome', radius: 2440, after: 13.5, width: 5.4, aside: true, fork: 'blockJ' }, // 위. 깊이 떨어져 높이 솟아야 닿는다
  { name: 'exitAhead', radius: 2180, after: 30, width: 7.2, fork: 'blockJ' }, // 오른쪽으로 다이빙
];

// 중력건이 떠 있는 곳. 세 번째 발판에서 앞으로 뛰어내려 솟을 때 지나는 길 옆이고,
// 가까이 지나가면 끌려온다. after = third의 오른쪽 끝에서(도), radius = 중심에서 총까지(px)
const GUN = { after: 45, radius: 725 };

// 쉘터의 잔해: 터널을 나와 튀어 오르는 길. 쉘터 오른쪽 끝에서, 바닥에서 잰 거리(px)
const SHELTER_DEBRIS = { x: -38, up: 60 };

export const PLATFORMS = [];
export const DEBRIS_SPOTS = [];

let edge = -13; // 앞 발판의 오른쪽 끝(도). 주인공은 0도에서 눈을 뜬다
for (const { radius, after, width, aside, debris = [], ...rest } of ROUTE) {
  const start = edge + after;
  const end = start + width;
  if (!aside) edge = end;
  const platform = new Platform({ ...rest, radius, arc: [start * RAD, end * RAD] });
  PLATFORMS.push(platform);
  for (const beyond of debris) DEBRIS_SPOTS.push({ angle: (end + beyond) * RAD, radius, heavy: false });
  if (!rest.shelter) continue;
  DEBRIS_SPOTS.push({ angle: end * RAD + SHELTER_DEBRIS.x / radius, radius: radius + SHELTER_DEBRIS.up, heavy: false, floor: platform });
  const arc = SHELTER_TUBE.map((x) => end * RAD + x / radius);
  PLATFORMS.push(new Platform({ name: `${rest.name}Roof`, radius: radius + SHELTER_ROOF, arc, passing: true }));
}

export const findPlatform = (name) => PLATFORMS.find((platform) => platform.name === name);

export const GUN_SPOT = { angle: findPlatform('third').end + GUN.after * RAD, radius: GUN.radius };

// 폭이 halfWidth × 2인 몸이 angle 위치에서 발판 위에 걸치는지
export function isOver(platform, angle, halfWidth) {
  const offset = angle - platform.angle;
  const wrapped = Math.atan2(Math.sin(offset), Math.cos(offset));
  return Math.abs(wrapped) <= (platform.length / 2 + halfWidth) / platform.radius;
}
