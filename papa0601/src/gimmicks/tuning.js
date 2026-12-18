// 구간 기믹의 조절값

// 광자 고리: 떨어지다 닿으면 올라타서 계속 도는 빛의 궤도
export const RING_RADIUS = 500; // 중심에서 발까지(px). 보라색 띠(450)보다 위라야 뛰어내려 다이빙할 수 있다
export const RIDES = 2; // 다시 시작하기 전까지 탈 수 있는 횟수. 다 쓰면 고리가 꺼진다
export const RIDE_SPEED = 400; // 도는 빠르기(px/s)
export const RING_DROP = 200; // 뛰어내리는 순간의 속도(px/s)
export const AIM_GAP = 20; // 미리 보이는 궤적은 블랙홀에서 이만큼 남았을 때 튄다고 본다(px)

// 중력파: 물결이 지날 때마다 발판 사이가 좁아졌다 넓어진다
export const WAVE_PERIOD = 6; // 한 번 좁아졌다 넓어지는 시간(초). 한 번 뛰면 2초쯤 떠 있으니 절반이 그보다 넉넉히 길어야 한다
export const WAVE_EASE = 0.7; // 움직이는 데 걸리는 시간(초). 나머지 시간은 멈춰 있다
export const WAVE_SHIFT = 250; // 넓어질 때 발판이 밀려나는 거리(px)
export const WAVE_SPEED = 520; // 눈에 보이는 물결이 퍼지는 빠르기(px/s)
