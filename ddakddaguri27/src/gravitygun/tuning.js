// 중력건 조절값

// 출력: 블랙홀에 가까우면 블랙홀이 방해해서 약해진다. 방향마다 따로 약해진다(limits.js).
//   up = 위(블랙홀 반대쪽)로 끌어올리거나 밀어 올리는 힘, side = 옆, down = 아래(블랙홀 쪽)
//   height = 블랙홀 중심에서 주인공 몸 중심까지(px). 표 사이의 높이는 양옆 값을 섞는다.
// 구간 경계를 옮기려면 height를, 세기를 바꾸려면 up/side/down을 고친다.
export const LIMITS = [
  { height: 450, up: 0, side: 0.35, down: 1 }, // 저궤도(보라 띠 안과 그 위): 위로는 거의 못 당기고 펜로즈가 주역
  { height: 750, up: 0.15, side: 0.35, down: 1 }, // 저궤도 끝
  { height: 800, up: 0.4, side: 0.7, down: 1 }, // 중궤도 시작
  { height: 1050, up: 0.6, side: 0.7, down: 1 }, // 중궤도 끝
  { height: 1100, up: 1, side: 1, down: 1 }, // 고궤도: 제 힘
];
export const WEAK_RANGE = 0.6; // 옆 출력이 0에 가까울 때 사거리가 줄어드는 비율

// 위로 억지로 당길 때: 빔이 빨갛게 떨리고 소리가 짧게 끊긴다
export const JAM_UP = 0.3; // 위 출력이 이보다 약한 곳에서(저궤도)
export const JAM_SLOPE = 0.5; // 힘의 방향이 이만큼 위를 향하면(0 = 옆, 1 = 바로 위). 0.5면 30도보다 가파를 때

export const RANGE = { fixed: 340, wave: 600, heavy: 600, light: 740 }; // 제 힘일 때 겨눌 수 있는 거리(px). wave = 중력파 발판, fixed = 나머지 움직이지 않는 발판. fixed를 늘리면 합치기와 펜로즈를 건너뛸 수 있게 된다
export const BREAK_RANGE = 1.25; // 잡은 뒤 이 배율만큼 멀어지면 끊긴다
export const AIM_SLACK = 110; // 조준이 발판에서 이만큼 벗어나도 잡는다(px)
export const STICKY_TIME = 0.14; // 조준이 잠깐 벗어나도 겨눈 발판을 기억하는 시간(초)

// 발판이 끌려오거나 밀려나는 빠르기(px/s)와 가속(px/s²). heavy가 작을수록 무거운 발판이 더 버틴다
export const PLATFORM_SPEED = { fixed: 0, heavy: 12, light: 460 };
export const PLATFORM_ACCEL = { fixed: 0, heavy: 40, light: 1700 };
export const CATCH_SPEED = 820; // 공중에서 가벼운 발판을 발밑으로 부를 때의 빠르기(px/s)
export const DOCK_GAP = 16; // 땅에서 당긴 발판이 멈추는 곳. 서 있는 발판 끝에서의 틈(px)
export const DOCK_DROP = 3; // 멈추는 높이. 이만큼 낮아야 걸어서 건너갈 때 뚫고 떨어지지 않는다(px)
export const HOVER_FALL = 240; // 가벼운 발판을 당기는 동안 주인공이 떨어지는 속도의 한도(px/s)

// 공중에서 무거운 발판으로 끌려갈 때
export const REEL_SPEED = 660; // px/s
export const REEL_ACCEL = 3600; // px/s²
export const REEL_SIDE = 0.55; // 블랙홀 가까이에서도 옆으로는 적어도 이만큼의 힘으로 끌려간다(0~1). 위로 오르는 힘은 LIMITS 그대로다
export const REEL_HOP = 230; // 땅에서 당기기 시작할 때 떠오르는 빠르기(px/s)
export const REEL_SAG = 0.25; // 끌려가는 동안 남는 중력의 한도(비율). 크면 블랙홀 가까이에서 끌려가다 떨어진다

// 공중에서 밀어낸 반동. 무거운 발판을 밀수록 세다
export const RECOIL_ACCEL = { fixed: 2900, heavy: 2900, light: 1300 }; // px/s²
export const RECOIL_SPEED = 520; // 반동으로 낼 수 있는 최고 속도(px/s)

// 에너지(가득 = 1). 펜로즈를 쓰거나 에너지 셀을 주우면 찬다. 펜로즈는 높은 데서 떨어져 블랙홀에 가까이서 쓸수록 많이 찬다
export const CHARGE = 1; // 펜로즈 세기(0~1)에 곱해 더하는 양
export const DRAIN_GROUND = 0.2; // 초당 닳는 양
export const DRAIN_AIR = 0.6; // 가득 차면 공중에서 1.7초쯤 쓸 수 있다
