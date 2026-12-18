// 구간 기믹의 조절값

// 가벼운 조각: 부딪치면 합쳐져 무거워진다. 배열은 무게 1, 2, 3(이상)의 값
export const CHIP_THRUST = [0.66, 1, 1.22]; // 점프 힘의 배율
export const CHIP_KICK = [130, 45, 22]; // 뛸 때 아래로 밀리는 세기(px/s)
export const MERGE_GAP = 20; // 옆으로 이만큼 가까우면 합쳐진다(px). 중력건의 DOCK_GAP보다 커야 한다
export const MERGE_RISE = 36; // 높이 차이가 이만큼 안이어야 합쳐진다(px)
export const MERGE_HINT = 320; // 겨눈 조각에서 이만큼 안의 짝을 점선으로 잇는다(px)

// 에너지 셀: 지나가면 중력건 에너지가 찬다
export const CELL_GAIN = 0.5; // 차는 양(가득 = 1)
export const CELL_BACK = 5; // 다시 나타나는 데 걸리는 시간(초)
export const CELL_REACH = 42; // 몸 중심이 이만큼 가까우면 줍는다(px)

// 파편 고리: 깊이 방향의 축을 두고 돈다. 앞쪽 절반에 있는 파편만 밟을 수 있다
export const ORBIT_SPEED = 100; // 높이 700에서 앞을 지나는 평균 빠르기(px/s)
export const ORBIT_FALLOFF = 0.8; // 블랙홀에서 멀수록 느려지는 정도. 0이면 어디서나 같다
export const ORBIT_WARN = 1.1; // 뒤로 돌아가기 전에 깜빡이는 시간(초)
export const ORBIT_GAP = 150; // 앞을 지나는 파편 사이의 가장 큰 빈틈(px). 작을수록 파편이 많아진다
export const ORBIT_RISE = 95; // 고리의 뒤쪽이 앞쪽보다 위로 보이는 높이(px)

// 무너지는 발판: 우주 쓰레기가 뭉친 것. 밟고 나서 흩어질 때까지의 시간은 발판마다 다르다(rings.js의 junk)
export const JUNK_BACK = 2.4; // 흩어지고 나서 다시 모이기 시작할 때까지(초)
export const JUNK_GATHER = 0.8; // 모여서 다시 밟을 수 있게 될 때까지(초)

// 중력파: 물결이 지날 때마다 발판 사이가 좁아졌다 넓어진다
export const WAVE_PERIOD = 5; // 한 번 좁아졌다 넓어지는 시간(초). 한 번 뛰면 1.2초쯤 떠 있으니 절반이 그보다 넉넉히 길어야 한다
export const WAVE_EASE = 0.6; // 움직이는 데 걸리는 시간(초). 나머지 시간은 멈춰 있다
export const WAVE_SHIFT = 160; // 넓어질 때 발판이 밀려나는 거리(px)
export const WAVE_WARN = 1; // 움직이기 전에 미리 알려 주는 시간(초)
export const WAVE_SPEED = 520; // 눈에 보이는 물결이 퍼지는 빠르기(px/s)

// 조석 늘어남: 블랙홀에 가까울수록 몸이 길고 가늘어진다(보이는 모습만. 발판에 닿는 크기는 그대로다)
export const STRETCH_START = 420; // 블랙홀 표면에서 이만큼 가까워지면 늘어나기 시작한다(px)
export const STRETCH_EXTRA = 0.8; // 표면에 닿을 때 늘어나는 정도. 0.8이면 키가 1.8배
export const STRETCH_CURVE = 1.35; // 클수록 바짝 다가갔을 때 확 늘어난다

// 쉘터: 천장이 낮은 터널. S로 웅크려야 들어가고, 안에서 눌린 몸이 힘을 모아 나가는 순간 튀어 오른다
export const SHELTER_TUBE = [-240, -60]; // 터널이 놓인 곳. 쉘터 오른쪽 끝에서 잰 터널의 왼쪽 끝과 오른쪽 끝(px)
export const SHELTER_ROOM = 40; // 바닥에서 천장까지(px). 늘어난 키보다는 낮고 웅크린 키보다는 높아야 한다
export const SHELTER_ROOF = 62; // 바닥에서 지붕 윗면까지(px)
export const CROUCH_PACE = 0.4; // 웅크렸을 때 걷는 빠르기(달리기의 비율)
export const PRESS_TIME = 2.4; // 힘이 가득 찰 때까지의 시간(초). 곧장 지나가면 3분의 2쯤 찬다
export const SNAP_REACH = [180, 480]; // 튀어 오르는 높이, 쉘터에서부터(px). [힘이 없을 때, 가득 찼을 때]
