extends "res://tests/support/test_case.gd"

## SpriteSheetLibrary가 CSV 표대로 정수 영역의 SpriteFrames를 만드는지.

func run() -> void:
	var data := GameDataLoader.load_from("res://data")
	var ids: Array[StringName] = [&"penrose_ring_charge", &"penrose_ring_burst", &"debris_heavy", &"flame_jet_loop"]
	var frames := SpriteSheetLibrary.build_sprite_frames(data, ids)
	check_eq(frames.get_frame_count(&"penrose_ring_charge"), 6, "링 모으기 6프레임")
	check_eq(frames.get_frame_count(&"penrose_ring_burst"), 6, "링 터지기 6프레임")
	check_eq(frames.get_frame_count(&"debris_heavy"), 8, "중량 잔해 8프레임")
	check(frames.get_animation_loop(&"flame_jet_loop"), "불꽃 반복")
	check(not frames.get_animation_loop(&"penrose_ring_burst"), "터지기 1회")
	var burst0 := frames.get_frame_texture(&"penrose_ring_burst", 0) as AtlasTexture
	check_eq(burst0.region, Rect2(0, 48, 48, 48), "프레임 6 = 둘째 줄 첫 칸")
	var heavy_last := frames.get_frame_texture(&"debris_heavy", 7) as AtlasTexture
	check_eq(heavy_last.region, Rect2(120, 72, 40, 36), "잔해 프레임 11 영역")
	check_eq(SpriteSheetLibrary.origin_offset(data.sprite_sheets[&"platforms"]), Vector2i(-48, -2), "발판 원점 = 윗면 가운데")

	# 우주인: 상태별 애니와 발 기준점 (32,48)
	var astro_ids: Array[StringName] = [&"astronaut_idle", &"astronaut_move", &"astronaut_charging", &"astronaut_airborne", &"astronaut_landing"]
	var astro := SpriteSheetLibrary.build_sprite_frames(data, astro_ids)
	check_eq(astro.get_frame_count(&"astronaut_idle"), 12, "대기 12프레임")
	check_eq(astro.get_frame_count(&"astronaut_move"), 16, "이동 16프레임")
	check_eq(astro.get_frame_count(&"astronaut_charging"), 3, "차징 3프레임")
	check_eq(astro.get_frame_count(&"astronaut_airborne"), 4, "체공 4프레임")
	check_eq((astro.get_frame_texture(&"astronaut_airborne", 0) as AtlasTexture).region, Rect2(0, 64, 64, 64), "체공 첫 칸 = 점프 03")
	var landing: Array = []
	for i in astro.get_frame_count(&"astronaut_landing"):
		landing.append((astro.get_frame_texture(&"astronaut_landing", i) as AtlasTexture).region.position)
	check_eq(landing, [Vector2(64, 128), Vector2(64, 0), Vector2(0, 0)], "착지 07 → 01 → 00")
	check(not astro.get_animation_loop(&"astronaut_landing") and astro.get_animation_loop(&"astronaut_idle"), "착지 1회, 대기 반복")
	for sheet_id in [&"astronaut_breath", &"astronaut_walk", &"astronaut_jump"]:
		check_eq(SpriteSheetLibrary.origin_offset(data.sprite_sheets[sheet_id]), Vector2i(-32, -48), "우주인 발 기준 %s" % sheet_id)
	check(data.credits.any(func(row: Dictionary) -> bool: return row.text == "Astronaut character art by Njuk.Wedang (Godofnjuk)"), "우주인 크레딧")
