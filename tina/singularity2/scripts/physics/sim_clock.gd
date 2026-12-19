class_name SimClock
extends RefCounted

## 시간 분리(GDD §9-3): raw_delta(실시간) / sim_delta(물리·발판). 펜로즈 다이빙 슬로우(dive_scale)와 히트스톱을 한 곳에서 계산한다.
## 같은 물리 프레임 안에서는 누가 몇 번 불러도 같은 dt를 돌려준다(발판·플레이어·중력총이 같은 시간을 쓴다).
## Engine.time_scale은 건드리지 않는다. sim_delta = raw_delta × dive_scale (히트스톱 중 0).
## raw_delta를 써야 하는 것: Horizon Skim Grace 0.46s, 히트스톱 타이머, 연출·오디오·UI 보간, 카메라 줌 보간.
##
## ── 읽기 전용 상태(hl-spaghetti-shader·hl-godot-architect가 읽는다) ──
##   SimClock.raw_delta, SimClock.sim_delta   이번 물리 프레임의 실시간·시뮬레이션 dt
##   SimClock.dive_scale                       0.042~1 다이빙 슬로우 배속
##   SimClock.dive_charge                      0~1 다이빙 응축도(잔해를 든 채 에르고스피어 샤프트 낙하, 지평선에 가까울수록 1)
##   SimClock.skim_active, SimClock.skim_left  지평선 임계 접촉 유예 중인지, 남은 실시간(초)
##   SimClock.hitstop_left, hitstop_active()   히트스톱 남은 실시간(초)
## 변화 알림은 PlayerBody.dive_state_changed 신호(상태를 바꾸는 쪽)로 보낸다.

static var dive_scale := 1.0
static var dive_charge := 0.0
static var skim_active := false
static var skim_left := 0.0
static var hitstop_left := 0.0
static var raw_delta := 0.0
static var sim_delta := 0.0
static var _frame := -1
static var _dt := 0.0

static func reset() -> void:
	dive_scale = 1.0
	dive_charge = 0.0
	skim_active = false
	skim_left = 0.0
	hitstop_left = 0.0
	raw_delta = 0.0
	sim_delta = 0.0
	_frame = -1
	_dt = 0.0

static func request_hitstop(duration: float) -> void:
	hitstop_left = maxf(hitstop_left, duration)

static func hitstop_active() -> bool:
	return hitstop_left > 0.0

## 이번 물리 프레임의 시뮬레이션 dt. real_dt = _physics_process delta(= raw_delta, time_scale 1 고정).
static func step(real_dt: float) -> float:
	var frame := Engine.get_physics_frames()
	if frame == _frame:
		return _dt
	_frame = frame
	raw_delta = real_dt
	if hitstop_left > 0.0:
		hitstop_left = maxf(0.0, hitstop_left - real_dt)
		_dt = 0.0
	else:
		_dt = real_dt * dive_scale
	sim_delta = _dt
	return _dt
