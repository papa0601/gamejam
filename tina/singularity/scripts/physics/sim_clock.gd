class_name SimClock
extends RefCounted

## 물리 시뮬레이션 시간. 펜로즈 다이빙 슬로우(dive_scale)와 히트스톱을 한 곳에서 계산한다.
## 같은 물리 프레임 안에서는 누가 몇 번 불러도 같은 dt를 돌려준다(발판·플레이어가 같은 시간을 쓴다).
## Engine.time_scale은 건드리지 않는다(UI·카메라는 실시간으로 돈다).

static var dive_scale := 1.0
static var hitstop_left := 0.0
static var _frame := -1
static var _dt := 0.0

static func reset() -> void:
	dive_scale = 1.0
	hitstop_left = 0.0
	_frame = -1
	_dt = 0.0

static func request_hitstop(duration: float) -> void:
	hitstop_left = maxf(hitstop_left, duration)

## 이번 물리 프레임의 시뮬레이션 dt. real_dt = _physics_process delta.
static func step(real_dt: float) -> float:
	var frame := Engine.get_physics_frames()
	if frame == _frame:
		return _dt
	_frame = frame
	if hitstop_left > 0.0:
		hitstop_left = maxf(0.0, hitstop_left - real_dt)
		_dt = 0.0
	else:
		_dt = real_dt * dive_scale
	return _dt
