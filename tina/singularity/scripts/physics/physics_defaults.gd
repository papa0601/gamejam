class_name PhysicsDefaults
extends RefCounted

## 아직 data/*.tres 스키마에 필드가 없는 프로토타입(HTML) 상수 모음. 담당: hl-physics-engineer.
## 단위(2단계 후속, WorldScale): *_GDD 상수 = GDD 월드 단위 원본(반경 척도).
## 같은 이름에서 접미사를 뗀 static var가 런타임 px 값이다(rescale()이 WorldScale.px_per_unit으로 한 번 계산).
## 접미사 없는 const는 단위 없음(비율·지수·시간·질량) 또는 화면 px(흔들림)라 그대로 쓴다.
## TODO(hl-godot-architect 요청): 아래 값들을 JumpConfig / GravityConfig / CameraConfig 필드로 옮긴다.
## 옮기기 전까지 임시 기본값이다. GDD 수치(R_EH, R_ERGO, 68%, 0.25s, 1.35x 등)는 여기 두지 않고 데이터에서 읽는다.

# ── 스파게티화 치수 (HTML step: stretch, naturalH, effectiveW) ──
const STRETCH_EXPONENT := 1.35
const STRETCH_EXTRA := 2.0 ## 최대 1 + 2 = 3배
const WIDTH_EXPONENT := 0.42 ## 폭 = base / stretch^0.42
const CROUCH_FACTOR := 0.52 ## 웅크림 키 비율
const CROUCH_LERP := 13.0
const CROUCH_WIDEN := 0.28

# ── 이동·점프 (HTML executeJump, step) ──
const AIR_CONTROL_GDD := 215.0
const INHERITED_TANGENT_SHARE := 0.78
const JUMP_RECOIL_SHARE := 0.6 ## 발판 vr -= m/(M+m) * vBase * 0.6
const LANDING_RECOIL_SHARE := 0.16
const LANDING_TOLERANCE_GDD := 5.0
const LANDING_RADIAL_BAND_GDD := 36.0
## 발 착지 접점이 발판 끝을 지나도 허용하는 거리. 플레이어 직립 충돌 폭(16px)과 별개다.
const LANDING_EDGE_SLACK := 6.25 ## 논리 px, HTML 8 × 25/32
const WALK_OFF_SLACK := 0.35 ## 발판 끝 + 몸 폭 * 0.35 넘으면 떨어짐
const GROUNDLESS_PLATFORM_MASS := 12.0 ## 코요테 점프(발판 없음)일 때 M
const ELASTIC_LIGHT_ONLY := true

# ── 질량추/잔해 보유 (HTML PLAYER_MASS_LOADED / LIGHT, LIGHT_BUFF_DURATION) ──
const PLAYER_MASS_LOADED_MULT := 1.45
const PLAYER_MASS_LIGHT_MULT := 0.65
const LIGHT_BUFF_DURATION := 4.0

# ── 쉘터 (HTML) ──
const SHELTER_COMPRESS_RATE := 0.9
const SHELTER_SNAP_MIN := 0.2
const SHELTER_PROBE_RANGE_GDD := 400.0 ## 외곽선 색 판정용 가장 가까운 쉘터 탐색 거리

# ── 발판 궤도 (HTML step) ──
const PLATFORM_VR_DAMP := 0.24 ## 초당 남는 비율
const PLATFORM_VT_DAMP := 0.28
const PLATFORM_MIN_THETA_R_GDD := 200.0
const FUSED_MAX_WIDTH_GDD := 120.0

# ── 카메라 (HTML speedZoom, 잠정 정수 단계안) ──
const SPEED_ZOOM_REFERENCE_GDD := 1400.0
const SPEED_ZOOM_MAX := 0.12
const SPEED_THRESHOLD_SHIFT_GDD := 120.0 ## 최고 속도에서 단계 임계값을 이만큼 낮춘다(넓은 단계가 먼저)
const SHAKE_DECAY := 28.0 ## 화면 px/초(환산 없음)

const BEND_SPEED_REFERENCE_GDD := 120.0 ## 머리 휨: 이 접선 상대속도에서 최대

# ── 펜로즈 (papa 상수 중 tuning.js 밖에 있던 것) ──
const PENROSE_MIN_REACH_MARGIN_PAPA := 40.0 ## rules.js boostReach: distance + 40
const DEBRIS_FALL_ACCEL_PAPA := 5000.0 ## Booster.stepDebris
const DEBRIS_FALL_START_PAPA := 300.0
const SHAKE_INTENSITY_MIN := 0.003 ## Impact.js camera.shake 세기(화면 폭 비율)
const SHAKE_INTENSITY_PER_POWER := 0.011
const SHAKE_MS_MIN := 120.0
const SHAKE_MS_PER_POWER := 180.0

# ── 런타임 px 값 (rescale) ──
static var AIR_CONTROL := AIR_CONTROL_GDD * WorldScale.DEFAULT_PX_PER_UNIT
static var LANDING_TOLERANCE := LANDING_TOLERANCE_GDD * WorldScale.DEFAULT_PX_PER_UNIT
static var LANDING_RADIAL_BAND := LANDING_RADIAL_BAND_GDD * WorldScale.DEFAULT_PX_PER_UNIT
static var SHELTER_PROBE_RANGE := SHELTER_PROBE_RANGE_GDD * WorldScale.DEFAULT_PX_PER_UNIT
static var PLATFORM_MIN_THETA_R := PLATFORM_MIN_THETA_R_GDD * WorldScale.DEFAULT_PX_PER_UNIT
static var FUSED_MAX_WIDTH := FUSED_MAX_WIDTH_GDD * WorldScale.DEFAULT_PX_PER_UNIT
static var SPEED_ZOOM_REFERENCE := SPEED_ZOOM_REFERENCE_GDD * WorldScale.DEFAULT_PX_PER_UNIT
static var SPEED_THRESHOLD_SHIFT := SPEED_THRESHOLD_SHIFT_GDD * WorldScale.DEFAULT_PX_PER_UNIT
static var BEND_SPEED_REFERENCE := BEND_SPEED_REFERENCE_GDD * WorldScale.DEFAULT_PX_PER_UNIT

## k(=WorldScale.px_per_unit)로 px 값을 다시 계산한다. WorldScale.set_px_per_unit()이 부른다.
static func rescale(k: float) -> void:
	AIR_CONTROL = AIR_CONTROL_GDD * k
	LANDING_TOLERANCE = LANDING_TOLERANCE_GDD * k
	LANDING_RADIAL_BAND = LANDING_RADIAL_BAND_GDD * k
	SHELTER_PROBE_RANGE = SHELTER_PROBE_RANGE_GDD * k
	PLATFORM_MIN_THETA_R = PLATFORM_MIN_THETA_R_GDD * k
	FUSED_MAX_WIDTH = FUSED_MAX_WIDTH_GDD * k
	SPEED_ZOOM_REFERENCE = SPEED_ZOOM_REFERENCE_GDD * k
	SPEED_THRESHOLD_SHIFT = SPEED_THRESHOLD_SHIFT_GDD * k
	BEND_SPEED_REFERENCE = BEND_SPEED_REFERENCE_GDD * k
