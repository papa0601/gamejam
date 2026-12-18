extends "res://tests/support/test_case.gd"

## 발판 그림 참조: platform_*.tres의 art_anim_id가 pixel-artist 대응표(platform_mapping.json)와 같은 시트 프레임을 가리키는지.
## 물리 수치는 검사하지 않는다(참조만). 쉘터는 조립형 shelter_assembly, 경량 잔해 시트도 함께 확인.

const MAPPING := "res://assets/imported/papa0601/platform_mapping.json"

func run() -> void:
	var data: GameDataSet = GameData.data
	var mapping: Variant = JSON.parse_string(FileAccess.get_file_as_string(MAPPING))
	check(mapping is Dictionary and mapping.has("frames"), "대응표 읽기")
	if not (mapping is Dictionary):
		return
	var by_type := {}
	for frame in mapping.frames:
		if frame.platform_type != null:
			by_type[StringName(frame.platform_type)] = frame
	for type_id in data.platform_types:
		var def: PlatformTypeDef = data.platform_types[type_id]
		check(not String(def.art_anim_id).is_empty(), "%s art_anim_id 있음" % type_id)
		if type_id == &"shelter":
			check_eq(def.art_anim_id, &"shelter_assembly", "쉘터 = 조립형")
			check_eq(def.art_sheet_id, &"shelter_tiles", "쉘터 시트")
			continue
		check(by_type.has(type_id), "대응표에 %s" % type_id)
		if not by_type.has(type_id) or not data.sprite_animations.has(def.art_anim_id):
			continue
		var anim: Dictionary = data.sprite_animations[def.art_anim_id]
		check_eq(anim.sheet_id, "platforms", "%s 시트 = platforms" % type_id)
		check_eq(int(anim.frames[0]), int(by_type[type_id].frame_index), "%s 프레임 = 대응표 frame_index" % type_id)
	check_eq(by_type.size(), 5, "대응표: 쉘터 외 5종")
	check(data.sprite_animations.has(&"debris_light_pickup"), "경량 잔해 애니 등록")
	check_eq(SpriteSheetLibrary.origin_offset(data.sprite_sheets[&"penrose_light_debris"]), Vector2i(-10, -10), "경량 잔해 원점 = 셀 (10,10)")
	check(data.credits.any(func(r: Dictionary) -> bool: return r.credit_id == "shelter"), "쉘터 크레딧")
	check(data.credits.any(func(r: Dictionary) -> bool: return r.credit_id == "penrose_light_debris"), "경량 잔해 크레딧")
