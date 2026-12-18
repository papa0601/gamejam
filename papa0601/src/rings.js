import { Platform } from './Platform.js';
import { ORBIT_GAP, SHELTER_ROOF, SHELTER_TUBE } from './gimmicks/tuning.js';

const RAD = Math.PI / 180;

// 맵. 블랙홀을 오른쪽으로 여러 바퀴 돌며 높아진다. 위에서부터 지나가는 순서다.
// 도구에는 순서가 있다. 대부분은 뛰어서 건너고, 점프로 닿지 않는 틈에서만 펜로즈를, 펜로즈로도 안 되는 곳에서만 중력건을 쓴다.
//   뛰어서 건너는 발판: gap = 앞 발판의 오른쪽 끝에서 이 발판의 왼쪽 끝까지(px), long = 길이(px)
//   날아서 건너는 발판: after = 같은 틈을 각도로(도), width = 폭(도)
//   radius = 블랙홀 중심에서 발판 윗면까지(px)
//   aside = 길옆 발판. 다음 발판의 틈은 이 발판을 건너뛰고 잰다
//   weight = 'light' | 'heavy', 없으면 움직이지 않는 발판. 중력건에는 모두 잡힌다
//   part = 잔해가 떠 있는 곳. 발판 오른쪽 끝에서 잰 거리(px) 목록. 없으면 여기서는 펜로즈를 쓸 수 없다
//   cell = 에너지 셀이 떠 있는 곳(gimmicks/Cells.js). [발판 오른쪽 끝에서 잰 거리, 윗면에서 잰 높이](px)의 목록
//   step = 징검다리. 밟아도 다시 시작할 곳이 되지 않는다
//   orbit = 화면 깊이 방향으로 도는 파편 고리(gimmicks/Orbit.js). span = 파편의 가운데가 옆으로 오가는 폭(px), rush = 빠르기의 배율(부푼 블랙홀에 쫓길 때는 더 빨리 돈다). 틈은 고리의 양 끝에서 잰다
//   junk = 우주 쓰레기가 뭉친 발판. 밟고 이만큼(초) 지나면 흩어졌다가 다시 뭉친다(gimmicks/Junk.js)
//   wave = 중력파에 밀리는 발판(gimmicks/GravityWave.js)
//   shelter = 낮은 터널이 놓인 발판. sink = 올라서 있는 동안 가라앉는 빠르기(px/s), dive = 튀어 오르는 길에 잔해가 있는지(gimmicks/Shelter.js)
//   wide = 건너편이 멀다. 여기서는 카메라가 물러나 있다
//   fork = 이 발판에 서야 나타나는 출구(chase/endings.js), secret = 관측실의 기록도 찾아야 나타나는 출구
//   veiled = 조각 셋을 합쳐야 나타나는 샛길(gimmicks/Lab.js)
// 지나온 발판은 무너진다(opening/Opening.js). 그래서 한 바퀴 넘게 돌아도 다이빙할 길이 비어 있다.
const ROUTE = [
  // 1. 점프와 펜로즈
  { name: 'wreck', radius: 400, after: 0, width: 26, part: [42] }, // 눈을 뜨는 시설 조각. 블랙홀로 가라앉는다
  { name: 'first', radius: 460, after: 33, width: 29 },
  { name: 'stepA1', radius: 475, gap: 80, long: 120, step: true },
  { name: 'stepA2', radius: 505, gap: 100, long: 100, step: true },
  { name: 'stepA3', radius: 605, gap: 80, long: 90, step: true }, // 꾹 눌러 뛰어야 오른다
  { name: 'second', radius: 540, gap: 140, long: 230, part: [-28] }, // 점프로는 닿지 않는 틈
  { name: 'ledge', radius: 600, after: 38, width: 24 },
  { name: 'orbitB', radius: 620, gap: 50, long: 130, orbit: { span: 810 } }, // 파편 고리 배우기: 가만히 타고만 있어도 건넌다
  { name: 'third', radius: 610, gap: 150, long: 300 }, // 여기서 길이 끊긴다. 솟는 길에 중력건이 떠 있다(GUN_SPOT)
  { name: 'perchA', radius: 720, gap: -250, long: 80, part: [-40], aside: true, step: true }, // 부품을 주우러 올라갔다 온다

  // 2. 중력건: 펜로즈로 솟아도 모자란 만큼을 당긴다
  { name: 'beyond', radius: 780, after: 72, width: 17.5, part: [-15] }, // 총 없이는 왼쪽 끝에 살짝 못 미친다
  { name: 'blockA', radius: 830, after: 59.5, width: 20, weight: 'heavy', cell: [[85, 110]] },
  { name: 'stepC1', radius: 860, gap: 170, long: 100, step: true, cell: [[480, 185]] },
  { name: 'orbitC1', radius: 910, gap: 90, long: 95, orbit: { span: 870 } },
  { name: 'orbitC2', radius: 820, gap: -250, long: 90, orbit: { span: 900 } }, // 안쪽 궤도가 더 빠르다
  { name: 'stepC4', radius: 760, gap: 100, long: 80, step: true },

  // 3. 쉘터. 배우기: 가라앉지 않고, 튀어 오르면 넓은 발판에 내려앉는다
  { name: 'shelterA', radius: 560, after: 11, width: 36, shelter: { sink: 0 } },
  { name: 'landing', radius: 550, after: 2, width: 40, part: [-28] },
  { name: 'shelf', radius: 590, after: 42, width: 24 }, // 펜로즈로 건넌다
  { name: 'stepD1', radius: 585, gap: 130, long: 95, step: true, junk: 2.2 }, // 무너지는 발판 배우기: 넉넉하다
  { name: 'stepD2', radius: 560, gap: 150, long: 85, step: true, junk: 1.8 },
  { name: 'stepD3', radius: 600, gap: 130, long: 85, step: true, junk: 1.5 },
  //    시험: 가라앉는 쉘터. 터널에서 충분히 눌려야 높은 발판에 오른다
  { name: 'shelterB', radius: 590, gap: 150, long: 430, shelter: { sink: 16 } },
  { name: 'highB', radius: 800, after: 14, width: 13, cell: [[430, 195]] },
  { name: 'orbitE1', radius: 875, gap: 70, long: 90, orbit: { span: 600 } },
  { name: 'orbitE2', radius: 780, gap: -220, long: 80, orbit: { span: 930 } },
  { name: 'orbitE3', radius: 870, gap: -220, long: 80, orbit: { span: 600 } },
  { name: 'stepE4', radius: 740, gap: 110, long: 85, step: true, junk: 1.4 },
  //    조합: 더 빨리 가라앉는다. 튀어 오른 높이로 다이빙하고 총으로 마무리한다
  { name: 'shelterC', radius: 560, after: 11, width: 34, shelter: { sink: 26, dive: true } },
  { name: 'blockS', radius: 1030, after: 62, width: 14, weight: 'heavy', part: [-18] },
  { name: 'raftA', radius: 1100, after: 38, width: 4.5, weight: 'light' },
  { name: 'raftB', radius: 1140, after: 17, width: 4.5, weight: 'light' },

  // 4. 조각 합치기. 조각이 틈 아래에 숨어 있어, 끌어 올려 합쳐야 발판 끝이 길어진다. 거기서 뛰어야 중력건이 다음 발판에 닿는다
  //    틈은 맨 끝에서 뛰어 당겨도(fixed 사거리) 닿지 않을 만큼 넓다
  { name: 'blockC', radius: 1170, after: 13, width: 17.4, weight: 'heavy', cell: [[-110, 60]], wide: true },
  { name: 'chipA', radius: 1060, gap: 40, long: 75, weight: 'light', aside: true, step: true },
  { name: 'chipB', radius: 975, gap: 60, long: 75, weight: 'light', aside: true, step: true },
  { name: 'blockM', radius: 1250, gap: 695, long: 290, cell: [[-100, 60]], wide: true },
  //    시험: 흩어진 조각이 셋. 둘이면 건너고, 셋을 다 합치면 샛길이 드러난다
  { name: 'chipC', radius: 1145, gap: 40, long: 75, weight: 'light', aside: true, step: true },
  { name: 'chipD', radius: 1060, gap: 70, long: 75, weight: 'light', aside: true, step: true },
  { name: 'chipE', radius: 985, gap: 20, long: 75, weight: 'light', aside: true, step: true },
  { name: 'blockN', radius: 1335, gap: 710, long: 280 },
  //    샛길: 셋을 다 합치면 드러난다. 파편 고리를 타고 관측실(gimmicks/Lab.js)에 들렀다가 blockW로 내려온다
  { name: 'sideA', radius: 1418, gap: -740, long: 90, aside: true, step: true, veiled: true },
  { name: 'sideB', radius: 1520, gap: -603, long: 90, aside: true, step: true, veiled: true },
  { name: 'orbitS', radius: 1570, gap: -470, long: 100, aside: true, veiled: true, orbit: { span: 870, rush: 1.6 } },
  { name: 'lab', radius: 1610, gap: 600, long: 380, aside: true, veiled: true },

  // 5. 중력파. 배우기: 아래에 그물 발판이 있어 떨어져도 다시 올라온다
  { name: 'waveA', radius: 1190, gap: 170, long: 170, wave: true, step: true },
  { name: 'netA', radius: 1080, gap: -195, long: 490, aside: true, step: true },
  { name: 'blockW', radius: 1205, gap: 330, long: 260 },
  //    무너지는 발판 시험: 높낮이가 바뀌는 셋을 멈추지 않고 건넌다
  { name: 'junkA', radius: 1245, gap: 165, long: 85, step: true, junk: 1.3 },
  { name: 'junkB', radius: 1195, gap: 190, long: 80, step: true, junk: 1.2 },
  { name: 'junkC', radius: 1260, gap: 160, long: 80, step: true, junk: 1.1 },
  { name: 'blockV', radius: 1215, gap: 195, long: 250 },
  //    중력파 시험: 그물이 없고, 떨어지면 blockV부터 다시 건넌다
  { name: 'waveB', radius: 1225, gap: 175, long: 130, wave: true, step: true },
  { name: 'stepF1', radius: 1250, gap: 330, long: 150 },
  { name: 'waveC', radius: 1230, gap: 190, long: 120, wave: true, step: true },
  { name: 'waveD', radius: 1250, gap: 170, long: 130, wave: true, step: true },
  { name: 'blockX', radius: 1250, gap: 335, long: 270 },
  { name: 'perchX', radius: 1360, gap: -230, long: 80, part: [-40], aside: true, step: true },
  //    조합: 펜로즈로 솟아 움직이는 발판을 중력건으로 잡는다
  { name: 'waveE', radius: 1270, after: 57, width: 11, wave: true, step: true },
  { name: 'stepF2', radius: 1300, gap: 335, long: 80, step: true },
  { name: 'waveF', radius: 1290, gap: 190, long: 130, wave: true, step: true },

  // 6. 추격. 배우기: 경고 뒤에 블랙홀이 부풀고, 천천히 쫓아온다. 뛰어서 달아난다(chase/tuning.js의 STAGES)
  { name: 'blockD', radius: 1290, gap: 335, long: 330 },
  { name: 'stepG1', radius: 1345, gap: 160, long: 110, step: true },
  { name: 'orbitG', radius: 1410, gap: 80, long: 100, orbit: { span: 870, rush: 1.9 } },
  { name: 'stepG2', radius: 1480, gap: 60, long: 95, step: true, junk: 1.3, cell: [[95, 135]] },
  { name: 'blockE', radius: 1560, gap: 180, long: 290, part: [-20] },
  //    시험: 빨라지고, 점프로 안 되는 틈에서 쫓아온 블랙홀로 다이빙한다
  { name: 'blockF', radius: 1540, after: 28, width: 18 },
  { name: 'stepH1', radius: 1600, gap: 180, long: 85, step: true },
  { name: 'orbitH1', radius: 1660, gap: 40, long: 95, orbit: { span: 580, rush: 2.1 } },
  { name: 'orbitH2', radius: 1735, gap: -230, long: 90, orbit: { span: 580, rush: 2.1 } },
  { name: 'blockG', radius: 1785, gap: 190, long: 290, part: [-20] },
  { name: 'blockH', radius: 1885, after: 38, width: 9, weight: 'heavy' },
  //    조합: 쫓기면서 중력파를 건너고, 쉘터를 지나 다이빙한다
  { name: 'waveG', radius: 1905, gap: 175, long: 150, wave: true, step: true },
  { name: 'stepI1', radius: 1955, gap: 330, long: 85, step: true, junk: 1.3, cell: [[95, 140]] },
  { name: 'stepI2', radius: 2005, gap: 190, long: 80, step: true },
  { name: 'waveH', radius: 1995, gap: 190, long: 150, wave: true, step: true },
  { name: 'blockI', radius: 2015, gap: 330, long: 270 },
  { name: 'shelterD', radius: 1905, gap: 70, long: 420, shelter: { sink: 0, dive: true } },
  { name: 'blockJ', radius: 2035, after: 28, width: 11, part: [-22, -375] },

  // 7. 갈림길: blockJ에서 출구로 갈라진다
  { name: 'exitBehind', radius: 2215, after: -46, width: 6.5, weight: 'heavy', aside: true, fork: 'blockJ' }, // 왼쪽으로 다이빙
  { name: 'exitHome', radius: 2475, after: 12, width: 5, weight: 'heavy', aside: true, fork: 'blockJ' }, // 위. 깊이 떨어져 높이 솟아야 닿는다
  { name: 'exitFar', radius: 2475, after: -28, width: 5, weight: 'heavy', aside: true, fork: 'blockJ', secret: true }, // 왼쪽 위. 관측실의 기록이 있어야 나타난다
  { name: 'exitAhead', radius: 2215, after: 27, width: 6.5, weight: 'heavy', fork: 'blockJ' }, // 오른쪽으로 다이빙
];

// 중력건이 떠 있는 곳. 세 번째 발판에서 앞으로 뛰어내려 솟을 때 지나는 길 옆이고,
// 가까이 지나가면 끌려온다. after = third의 오른쪽 끝에서(도), radius = 중심에서 총까지(px)
const GUN = { after: 45, radius: 725 };

// 쉘터의 잔해: 터널을 나와 튀어 오르는 길. 쉘터 오른쪽 끝에서, 바닥에서 잰 거리(px)
const SHELTER_DEBRIS = { x: -38, up: 60 };

export const PLATFORMS = [];
export const DEBRIS_SPOTS = [];
export const CELL_SPOTS = [];
export const ORBITS = []; // [{ name, radius, middle(고리 가운데, rad), span, long, rush, cars: [발판] }]

// 앞을 지나는 파편 사이의 빈틈이 ORBIT_GAP을 넘지 않게 하는 개수
const shardsFor = (span, long) => Math.ceil(Math.PI / Math.asin(Math.min(1, (ORBIT_GAP + long) / span)));

let edge = -13 * RAD; // 앞 발판의 오른쪽 끝(rad). 주인공은 0도에서 눈을 뜬다
for (const { radius, after, width, gap, long, aside, part = [], cell = [], orbit, ...rest } of ROUTE) {
  const start = edge + (gap === undefined ? after * RAD : gap / radius);
  const length = orbit ? orbit.span + long : long; // 고리면 고리 전체의 폭(px)
  const end = start + (length === undefined ? width * RAD : length / radius);
  if (!aside) edge = end;
  if (orbit) {
    const cars = Array.from({ length: shardsFor(orbit.span, long) }, (_, i) => {
      const left = start; // 처음 자리는 Orbit.js가 정한다
      return new Platform({ ...rest, name: `${rest.name}-${i}`, radius, arc: [left, left + long / radius], step: true });
    });
    PLATFORMS.push(...cars);
    ORBITS.push({ name: rest.name, radius, middle: (start + end) / 2, span: orbit.span, long, rush: orbit.rush ?? 1, cars });
    continue;
  }
  const platform = new Platform({ ...rest, radius, arc: [start, end] });
  PLATFORMS.push(platform);
  for (const x of part) DEBRIS_SPOTS.push({ angle: end + x / radius, radius, heavy: false });
  for (const [x, up] of cell) CELL_SPOTS.push({ angle: end + x / radius, radius: radius + up, floor: platform });
  if (!rest.shelter) continue;
  if (rest.shelter.dive) {
    DEBRIS_SPOTS.push({ angle: end + SHELTER_DEBRIS.x / radius, radius: radius + SHELTER_DEBRIS.up, heavy: false, floor: platform });
  }
  const arc = SHELTER_TUBE.map((x) => end + x / radius);
  PLATFORMS.push(new Platform({ name: `${rest.name}Roof`, radius: radius + SHELTER_ROOF, arc, step: true }));
}

export const findPlatform = (name) => PLATFORMS.find((platform) => platform.name === name);

export const GUN_SPOT = { angle: findPlatform('third').end + GUN.after * RAD, radius: GUN.radius };

// 폭이 halfWidth × 2인 몸이 angle 위치에서 ahead초 뒤의 발판 위에 걸치는지
export function isOver(platform, angle, halfWidth, ahead = 0) {
  if (platform.loose || platform.behindIn?.(ahead)) return false; // 흩어졌거나 고리 뒤쪽에 있다
  const offset = angle - platform.angleIn(ahead);
  const wrapped = Math.atan2(Math.sin(offset), Math.cos(offset));
  return Math.abs(wrapped) <= (platform.length / 2 + halfWidth) / platform.radius;
}
