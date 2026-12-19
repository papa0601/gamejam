class_name PlatformTypeDef
extends Resource

## 발판 종류 정적 정의 (GDD §6, 6종). 런타임 상태(위치·속도·균열 진행)는 physics의 발판 노드가 따로 가진다.
## 스키마 = godot-architect, 수치 = hl-physics-engineer, 그림 = hl-pixel-artist.
## 원본 수치: tina/사건의 지평선 네 개의 라그랑주.html createPlatform()·sectorPlatformAt().
## 원칙 1: 모든 발판은 강체(RigidBody2D)다. 이 정의에는 변형(스파게티화) 항목이 없다.

enum Gimmick { NONE, SHELTER, BREAKABLE, SATELLITE }

@export var type_id: StringName
@export var display_name := ""
@export var mass_class: StringName = &"medium" ## data/mass_balance.csv의 mass_class 참조
@export var mass := 2.6 ## HTML p.mass
@export var default_width := 94.0 ## 월드 단위
@export var height := 20.0
@export var infall_drift := 7.6 ## 블랙홀 쪽 추락 속도 (HTML infallDrift)
@export var gimmick: Gimmick = Gimmick.NONE
@export_group("쉘터 (gimmick = SHELTER)")
@export var shelter_clearance := 0.0 ## 진입 가능 최대 키 (HTML SHELTER_CLEARANCE_STD 48, 스폰 시 44~58)
@export var roof_thickness := 0.0
@export_group("파괴 미행성체 (gimmick = BREAKABLE)")
@export var break_delay := 0.0 ## 밟은 뒤 부서지기까지(초) (HTML crackTimer >= 0.6)
@export_group("독립 인공위성 (gimmick = SATELLITE)")
@export var satellite_speed_min := 0.0 ## 자체 접선 속도 (HTML 72~120, 방향 무작위)
@export var satellite_speed_max := 0.0
@export var satellite_flip_min := 0.0 ## 방향 전환 주기(초) (HTML 3.5~6.5)
@export var satellite_flip_max := 0.0
@export_group("표시")
@export var theme_note := "" ## GDD §6 테마 에셋 변주
@export var art_sheet_id: StringName ## data/sprite_sheets.csv 참조. 비어 있으면 아직 그림 없음
## data/sprite_animations.csv 참조(그림 한 장 = 프레임 하나). 대응표 원본: res://assets/imported/papa0601/platform_mapping.json
## (pixel-artist). 쉘터는 조립형(shelter_assembly). 비어 있으면 미정. 물리 수치(충돌 폭 등)는 여기서 정하지 않는다.
@export var art_anim_id: StringName

func validate(mass_classes: Dictionary, sheet_ids: Dictionary) -> PackedStringArray:
	var errors := PackedStringArray()
	var label := "platform %s" % type_id
	if String(type_id).is_empty():
		errors.append("platform: type_id가 비어 있습니다")
	if not mass_classes.has(mass_class):
		errors.append("%s: mass_class '%s'가 mass_balance.csv에 없습니다" % [label, mass_class])
	if mass <= 0.0 or mass > 100.0:
		errors.append("%s: mass 범위(0, 100] 오류: %s" % [label, mass])
	if default_width <= 0.0 or height <= 0.0:
		errors.append("%s: 크기는 양수여야 합니다" % label)
	if infall_drift < 0.0:
		errors.append("%s: infall_drift는 0 이상" % label)
	if gimmick == Gimmick.SHELTER and (shelter_clearance <= 0.0 or roof_thickness <= 0.0):
		errors.append("%s: 쉘터는 clearance·roof_thickness가 필요합니다" % label)
	if gimmick == Gimmick.BREAKABLE and break_delay <= 0.0:
		errors.append("%s: 파괴 미행성체는 break_delay가 필요합니다" % label)
	if gimmick == Gimmick.SATELLITE and (satellite_speed_min <= 0.0 or satellite_speed_min > satellite_speed_max or satellite_flip_min <= 0.0 or satellite_flip_min > satellite_flip_max):
		errors.append("%s: 인공위성 속도·주기 범위 오류" % label)
	if not String(art_sheet_id).is_empty() and not sheet_ids.has(art_sheet_id):
		errors.append("%s: art_sheet_id '%s'가 sprite_sheets.csv에 없습니다" % [label, art_sheet_id])
	return errors
