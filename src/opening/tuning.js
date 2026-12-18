// 오프닝 연출의 조절값

// 눈뜨기(초)
export const LIE_TIME = 1.5; // 쓰러져 있는 시간. 아무 키나 누르면 바로 일어난다
export const RISE_TIME = 0.55; // 일어나는 시간
export const WAKE_ZOOM = 1.4; // 눈을 뜰 때 카메라가 다가가 있는 정도

// 가라앉는 시설 조각
export const SINK_SPEED = 2; // 처음 가라앉는 속도(px/s)
export const SINK_RAMP = 6; // 작을수록 빨리 빨라진다(초)

// 그래플링 훅
export const CATCH_DISTANCE = 60; // 이만큼 가까우면 잡는다(px)
export const SLOW_SCALE = 0.03; // 잡은 순간의 시간 빠르기
export const SLOW_IN_TIME = 0.22; // 느려지는 데 걸리는 시간(초)
export const DRIFT_LIMIT = 30; // 느려진 동안 이만큼 흘러가면 완전히 멈춘다(px)
export const LINK_DELAY = 0.3; // 잡고 나서 점선이 이어지기까지(초)
export const LINK_TIME = 0.12; // 점선이 팍 뻗는 시간(초)
export const PROMPT_DELAY = 0.35; // 점선이 이어지고 버튼이 나타나기까지(초)
export const AIM_SLACK = 12; // 조준이 발판에서 이만큼 벗어나도 맞은 것으로 친다(도)
export const FIRE_TIME = 0.1; // 갈고리가 날아가는 시간(초)
export const PULL_TIME = 0.6; // 끌려가는 시간(초)
export const PULL_ARC = 45; // 끌려가며 위로 휘는 높이(px)
