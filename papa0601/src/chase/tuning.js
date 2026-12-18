// 마지막 추격과 끝 화면의 조절값

export const CALM_SIZE = 310; // 평소의 블랙홀 반지름(px)
export const WARN_TIME = 2.6; // 추격이 시작된다고 알려 주는 시간(초). 그동안 블랙홀은 그대로다
export const SWELL_TIME = 2.5; // 경고 뒤에 부풀어 오르는 시간(초)
export const GRACE_TIME = 1; // 죽고 다시 시작했을 때 쫓아오기 전에 기다려 주는 시간(초)

// 추격의 단계. from 발판에 다시 시작할 곳이 생기면 그 단계가 된다.
//   headStart = 부풀었을 때와 다시 시작할 때, 발판에서 블랙홀 표면까지의 거리(px)
//   rise = 쫓아 올라오는 빠르기(px/s)
export const STAGES = [
  { from: 'blockD', headStart: 640, rise: 24 }, // 배우기
  { from: 'blockF', headStart: 540, rise: 50 }, // 시험
  { from: 'blockH', headStart: 720, rise: 32 }, // 조합: 중력파를 기다릴 시간이 있어야 한다
  { from: 'blockI', headStart: 560, rise: 50 },
  { from: 'blockJ', headStart: 540, rise: 46 }, // 갈림길
];
export const FAR_GAP = 760; // 주인공이 이보다 멀어지면 더 빨리 쫓아온다(px). 긴장이 풀리지 않게
export const FAR_SPEED = 130; // 그때의 빠르기(px/s)
