extends "res://tests/support/test_case.gd"

## 자동 길이 수축, 속도 앞당김, 쉘터 표시 치수.

func run() -> void:
	var g := GameData.data.gravity
	var config := GameData.data.camera
	var output := Vector2i(1920, 1080)
	var fast := WorldScale.to_px(1400.0)
	var steps := ZoomSteps.new()
	check_eq(steps.requested_step(config, g.r_event_horizon, 0.0, output), Vector2i(480, 270), "지평선 시야")
	check_eq(steps.requested_step(config, g.r_start, 0.0, output), Vector2i(640, 360), "시작 시야")
	check_eq(steps.requested_step(config, g.r_target, 0.0, output), Vector2i(960, 540), "상층 시야")
	check_eq(ZoomSteps.speed_shift(0.0), 0.0, "정지 시 앞당김 0")
	check_eq(ZoomSteps.effective_radius(g.r_start, fast), g.r_start + 120.0, "고속에서 유효 반경 120 증가")
	# 쉘터 가시 키 = ceil
	check_eq(PlayerBody.visible_height_of(48.0), 48, "정수 키 그대로")
	check_eq(PlayerBody.visible_height_of(48.01), 49, "48.01 → 49 (정수 게이트 초과 판정과 일치)")
