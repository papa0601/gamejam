// 오프닝 연출의 조절값

// 눈뜨기(초)
export const LIE_TIME = 1.5; // 쓰러져 있는 시간. 아무 키나 누르면 바로 일어난다
export const RISE_TIME = 0.55; // 일어나는 시간
export const WAKE_ZOOM = 1.4; // 눈을 뜰 때 카메라가 다가가 있는 정도

// 가라앉는 시설 조각
export const SINK_SPEED = 2; // 처음 가라앉는 속도(px/s)
export const SINK_RAMP = 6; // 작을수록 빨리 빨라진다(초)

// 중력건을 얻는 장면
export const MAGNET_RANGE = 220; // 주인공이 이만큼 가까워지면 총이 끌려온다(px). 0이면 자석 없음
export const MAGNET_SPEED = 420; // 끌려오는 빠르기(px/s). 가까울수록 이 값에 가까워진다
export const CATCH_DISTANCE = 34; // 이만큼 가까우면 손에 잡힌다(px)
export const SLOW_SCALE = 0.1; // 잡은 뒤의 시간 빠르기(1이 보통). 멈추지 않고 계속 이 속도로 흐른다
export const SLOW_IN_TIME = 0.8; // 감속 시간(초). 길수록 날아가던 기세로 더 멀리 밀려가며 느려진다
export const GLIDE_SPEED = 480; // 잡은 뒤 감속하는 동안 발판 앞까지 흘러가는 속도의 한도(px/s)
export const GLIDE_SHORT = 120; // 발판 왼쪽 끝에 이만큼 못 미친 곳까지 흘러간다(px). 짧게 당겨 착지를 맞추게
export const GLIDE_GRAVITY = 0.03; // 흘러가는 동안의 중력 비율. 오래 기다려도 거의 가라앉지 않는다
export const BLUR_STRENGTH = 9; // 화면 맨 가장자리가 흐려지는 폭(px). 0이면 블러 없음
export const BLUR_START = 0.55; // 흐려지기 시작하는 곳(화면 가운데 0, 옆 끝 1). 작을수록 안쪽까지 흐리다
export const BLUR_IN_TIME = 0.6; // 블러가 서서히 들어오는 시간(초)
export const BLUR_OUT_TIME = 0.08; // 발사하면 블러가 빠지는 시간(초)
export const LINK_DELAY = 0.6; // 잡고 나서 점선이 이어지기까지(초)
export const LINK_TIME = 0.12; // 점선이 팍 뻗는 시간(초)
export const PROMPT_DELAY = 0.3; // 점선이 이어지고 커서 시연이 시작되기까지(초)
export const AIM_SLACK = 12; // 조준이 발판에서 이만큼 벗어나도 맞은 것으로 친다(도)
export const FIRE_TIME = 0.1; // 빔이 뻗는 시간(초)
export const PULL_TIME = 0.75; // 끌려가는 시간(초). 그동안 좌클릭을 누르고 있어야 한다
export const PULL_ARC = 45; // 끌려가며 위로 휘는 높이(px)
