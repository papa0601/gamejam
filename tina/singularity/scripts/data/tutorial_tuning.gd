class_name TutorialTuning
extends Resource

## 선형 진행 튜토리얼 상수 (GDD §9-2). 원본: papa0601/godot/scripts/opening/tuning.gd(OpeningTuning).
## 스키마·값 = godot-architect. 거리는 GDD 월드 단위(런타임에서 WorldScale.to_px로 환산), 시간은 실시간 초.
## 발판 배치는 data/tutorial_course.csv.

@export_group("기상")
@export var lie_time := 1.5 ## 누운 채 입력이 잠기는 시간(아무 키나 누르면 skip_lie_after 뒤로 앞당김)
@export var skip_lie_after := 0.5

@export_group("잔해 침몰 (wake 발판)")
@export var sink_speed := 3.2 ## GDD 단위/초. 원본 SINK_SPEED 2.0(papa px)
@export var sink_ramp := 6.0 ## 초. 속도 = sink_speed · (1 + (t / ramp)²)

@export_group("중력총 줍기")
@export var magnet_range := 96.0 ## 이 거리 안이면 아이템이 플레이어 쪽으로 끌려온다
@export var magnet_speed := 260.0 ## GDD 단위/초
@export var catch_distance := 20.0
@export var return_speed := 60.0 ## 범위 밖이면 제자리로 돌아가는 속도

@export_group("안내")
@export var prompt_closeness := 0.6 ## 펜로즈 안내: 잔해 소지·낙하 중 power가 이 값보다 크면 [SPACE]
@export var prompt_fade := 0.12

## 삼키기 낙하 속도·가속은 physics 소유 PhysicsTuning.swallow_initial_speed / swallow_accel.

func validate() -> PackedStringArray:
	var errors := PackedStringArray()
	if lie_time < 0.0 or skip_lie_after < 0.0 or sink_ramp <= 0.0:
		errors.append("tutorial_tuning: 시간 값 범위 오류")
	if magnet_range <= catch_distance or catch_distance <= 0.0 or magnet_speed <= 0.0:
		errors.append("tutorial_tuning: 0 < catch_distance < magnet_range, magnet_speed > 0")
	return errors
