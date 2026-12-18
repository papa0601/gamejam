// 펜로즈 부스터의 조절값. 손맛은 전부 여기서 바꾼다.

// 에르고스피어(보라색 띠)의 두께, 블랙홀 표면에서부터(px). 몸 중심이 이 안이면 펜로즈, 밖이면 밀기
export const ERGO_WIDTH = 140;

// 펜로즈 세기 = 떨어진 높이 × 누른 순간 블랙홀과의 가까움. 정답 거리는 없고, 버틸수록 이득이다.
export const FULL_DROP = 520; // 이만큼 떨어지면 높이 쪽은 최대(px). 오프닝에서 가장 높은 발판은 350 안팎이다
export const CLOSENESS_CURVE = 1.5; // 클수록 마지막 순간까지 버텨야 이득이 커진다
// 튀어 오르는 정점의 목표, 블랙홀 표면에서의 거리(px). 물리 스텝 오차로 실제 정점은 조금 낮다.
export const WEAK_REACH = 150;
export const FULL_REACH = 770;
export const MAX_LIFT = 2; // 아주 높은 데서 떨어졌을 때 FULL_REACH를 넘어서는 한도(FULL_DROP의 몇 배까지 쳐 주는지)

// 밀기(에르고스피어 밖)
export const PUSH_SPEED = 250; // 무게 1인 잔해를 밀었을 때의 반동(px/s)
export const LIGHT_WEIGHT = 1;
export const HEAVY_WEIGHT = 1.6;

// 슬로우: 틈으로 다이빙하면, 삼켜지기 직전에만 시간이 부드럽게 느려진다.
// 가장 느릴 때 화면상 CRAWL_SPEED로 다가가도록 맞춰서, 높은 데서 빠르게 떨어져도 고민할 시간은 비슷하다.
export const SLOW_GAP = 70; // 블랙홀 표면까지 이만큼 남았을 때부터 느려진다(px). 확 느껴지는 건 40px쯤부터
export const SLOWEST_GAP = 4; // 여기서 가장 느리다(px)
export const CRAWL_SPEED = 35; // 작을수록 더 느려진다(px/s)
export const RELEASE_STEPS = 10; // 쏜 뒤 원래 속도로 풀리는 길이(물리 스텝, 60 = 1초)

// 궤적 미리보기
export const PREVIEW_STEPS = 280; // 미리 보는 길이(물리 스텝)
export const DOT_GAP = 17; // 점선 간격(px)

// 신호와 반동
export const DANGER_GAP = 45; // 블랙홀 표면이 이만큼 가까우면 위험 신호가 번쩍인다(px)
export const HIT_STOP = [0.08, 0.12]; // 부스트 순간 잠깐 멈추는 시간(초): 약할 때, 셀 때
export const HIT_STOP_POWER = 0.35; // 이보다 약하게 튀면 멈추지 않는다

export const EFFECT_SCALE = 1; // 고리와 입자 그림의 크기

// 잔해
export const HOVER = 28; // 발판 위로 떠 있는 높이(px)
export const PICKUP_DISTANCE = 32; // 이만큼 가까우면 저절로 집는다(px)
export const RETURN_TIME = 4; // 쓴 잔해가 제자리에 다시 나타나기까지(초)
