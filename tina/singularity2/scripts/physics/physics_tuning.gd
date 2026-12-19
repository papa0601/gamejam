class_name PhysicsTuning
extends Resource

## GDD §9 (2026-12-19 2차 개정) 생태계·궤도 조절값. 스키마·수치 담당 = hl-physics-engineer.
## 데이터: res://data/physics_tuning.tres. 단위 = GDD 월드 단위(반경 척도는 WorldScale이 로드 때 ×k).
## GameDataSet에 필드가 생기기 전까지 PhysicsTuning.current()가 직접 읽는다(hl-godot-architect 연결 대기).

const DATA_PATH := "res://data/physics_tuning.tres"

@export_group("궤도 (§9-1 공전 속도 상향)")
@export var orbit_speed_scale := 3.0 ## 전체 공전 각속도 배율(케플러 차등 유지, 위성 자체 속도 포함)

@export_group("밀도 (§9-1 밀도 하향)")
@export var density_scale := 0.3675 ## 발판 밀도 배율. 초기 채우기 고리당 개수·유입 주기에 적용
@export var fill_count_lower := 18 ## 이전 고리당 개수(배율 적용 전): r < fill_count_lower_r_max
@export var fill_count_middle := 22 ## r < fill_count_middle_r_max
@export var fill_count_upper := 24
@export var fill_count_lower_r_max := 1200.0
@export var fill_count_middle_r_max := 2100.0
@export var fill_cap_share := 0.8 ## 초기 채우기는 platform_cap × 이 비율까지만(나머지는 유입 몫, 340 상한 유지)

@export var platform_variant_chance := 0.35 ## 지원 종류에 새 그림을 선택할 확률

@export_group("다이빙 샤프트 (§9-1)")
@export var dive_shaft_count := 3 ## 시작 시 비워 두는 수직 낙하 통로 수(시작 각도 기준 등간격)
@export var dive_shaft_width_deg := 9.0 ## 통로 각도 폭(도)
@export var dive_shaft_offset_deg := 12.0 ## 첫 통로 중심 = 시작 각도 + 이 값(순행 앞쪽)
@export var dive_shaft_r_max := 2250.0 ## 이 반경 아래만 비운다(R_ERGO로 떨어지는 구간)

@export_group("유입 (R_TARGET 10000 대응)")
@export var outer_spawn_above_player := 900.0 ## 외곽 유입 최소 오프셋(GDD). 실제 시작 = max(이 값, 최대 시야 밖 + 여유) ~ + span (월드 끝에만 쌓여 상한을 막는 것 방지)
@export var outer_spawn_view_margin := 64.0 ## 외곽 유입이 가장 넓은 시야 경계 밖으로 더 떨어지는 여유(GDD, 원칙 4: 화면 밖에서 들어옴)
@export var outer_spawn_span := 1600.0
@export var climb_wait_slack := 0.35 ## 상층 등반 발판: 즉시 완충 점프 착지점보다 발판 반폭 × 이 비율만큼 앞에 둔다(기다리며 맞출 여유)
@export var climb_max_shift := 2.5 ## 착지점이 희박대 안이면 출구 바깥에 두되, 발판 반폭 × 이 값 이내로만 옮긴다

@export_group("튜토리얼 삼키기 (§9-2)")
@export var swallow_initial_speed := 40.0 ## 삼키기 시작 반경 낙하 속도(GDD/s)
@export var swallow_accel := 420.0 ## 반경 낙하 가속(GDD/s², 중력 계수 곱). 공전은 유지 → 안쪽 나선 수축

static var _current: PhysicsTuning

## 데이터 파일(없으면 기본값). 테스트·튜닝은 set_current()로 바꿔 끼운다.
static func current() -> PhysicsTuning:
	if _current == null:
		_current = load(DATA_PATH) as PhysicsTuning if ResourceLoader.exists(DATA_PATH) else null
		if _current == null:
			_current = PhysicsTuning.new()
	return _current

static func set_current(t: PhysicsTuning) -> void:
	_current = t
	WorldScale.invalidate()

func fill_count_for(r_gdd: float) -> int:
	var base := fill_count_lower if r_gdd < fill_count_lower_r_max else (fill_count_middle if r_gdd < fill_count_middle_r_max else fill_count_upper)
	return maxi(1, roundi(base * density_scale))

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if orbit_speed_scale <= 0.0:
		errors.append("physics_tuning: orbit_speed_scale > 0")
	if density_scale <= 0.0 or density_scale > 1.0:
		errors.append("physics_tuning: density_scale (0, 1]")
	if not (0.0 <= platform_variant_chance and platform_variant_chance <= 1.0):
		errors.append("physics_tuning: platform_variant_chance [0, 1]")
	if fill_cap_share <= 0.0 or fill_cap_share > 1.0:
		errors.append("physics_tuning: fill_cap_share (0, 1]")
	if dive_shaft_count < 0 or dive_shaft_width_deg < 0.0:
		errors.append("physics_tuning: 다이빙 샤프트 값은 음수 불가")
	if swallow_accel <= 0.0 or swallow_initial_speed < 0.0:
		errors.append("physics_tuning: 삼키기 가속 > 0")
	return errors
