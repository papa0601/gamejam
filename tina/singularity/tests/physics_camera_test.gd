extends "res://tests/support/test_case.gd"

## 카메라: 길이 수축(낮을수록 좁음), 버퍼 단계(render pixel_world_view 계약) + 히스테리시스,
## 전술 한 단계 넓게(1080p 1920×1080, base_height 540), 속도 앞당김, zoom 1x 고정, 쉘터 가시 키 = ceil.

func run() -> void:
	var data := WorldScale.px_data(GameData.data) # 시야·속도 px, ZoomSteps의 r은 GDD 고도
	var fast_v := WorldScale.to_px(1400.0) # HTML 속도 줌 기준 1400 GDD/s = 875 px/s
	var c := data.camera
	var g := data.gravity
	# 연속 목표 시야
	check(PolarCamera.contracted_height(c, g, WorldScale.to_px(600.0)) < PolarCamera.contracted_height(c, g, WorldScale.to_px(2000.0)), "길이 수축: 낮을수록 좁음")
	check_eq(PolarCamera.contracted_height(c, g, g.r_event_horizon), c.view_height_at_event_horizon, "R_EH 시야")
	check_eq(PolarCamera.contracted_height(c, g, g.r_target), c.view_height_at_target, "R_TARGET 시야")
	check_eq(PolarCamera.target_world_height(c, g, WorldScale.to_px(1500.0), true, 0.0), PolarCamera.contracted_height(c, g, WorldScale.to_px(1500.0)) * c.tactical_view_multiplier, "전술 배율 곱")
	check(PolarCamera.target_world_height(c, g, WorldScale.to_px(1500.0), false, fast_v) > PolarCamera.target_world_height(c, g, WorldScale.to_px(1500.0), false, 0.0), "속도 줌: 빠를수록 넓음")

	# 2026-12-19 오너 시야 확대: base_height 540 → 1080p 사다리 270 / 360 / 540(기본) / 1080(전술), k 4/3/2/1
	var near := Vector2i(480, 270)
	var base := Vector2i(960, 540)
	var wide := Vector2i(1920, 1080)
	var hd := Vector2i(1920, 1080)
	var mid := Vector2i(640, 360)
	# 히스테리시스 (requested_step 사다리, 1080p 정지 경계: 하강 540→360 @1428, 상승 360→540 @1573)
	var s := ZoomSteps.new()
	check_eq(s.requested_step(c, 2000.0, 0.0, false, hd), base, "r 2000 → 960×540 (첫 호출은 가장 가까운 단계)")
	check_eq(s.requested_step(c, 1431.0, 0.0, false, hd), base, "r 1431(1428 위) → 아직 기본")
	check_eq(s.requested_step(c, 1425.0, 0.0, false, hd), mid, "r ≤ 1428 → 640×360")
	check_eq(s.requested_step(c, 1570.0, 0.0, false, hd), mid, "r 1570(1573 아래) → 아직 640×360")
	check_eq(s.requested_step(c, 1576.0, 0.0, false, hd), base, "r ≥ 1573 → 기본")
	# 전술 한 단계 넓게 (토글 즉시 가장 가까운 단계)
	check_eq(s.requested_step(c, 2000.0, 0.0, true, hd), wide, "전술 기본 → 1920×1080")
	s.requested_step(c, 1200.0, 0.0, false, hd)
	check_eq(s.requested_step(c, 1200.0, 0.0, true, hd), base, "전술 저고도 → 960×540 (사다리에 720 단계 없음)")
	# 속도 앞당김 (고속이면 경계 120 GDD 앞당김: 하강 @1308, 상승 @1453)
	var fast := ZoomSteps.new()
	check_eq(fast.requested_step(c, 1500.0, fast_v, false, hd), base, "고속 시작")
	check_eq(fast.requested_step(c, 1350.0, fast_v, false, hd), base, "고속이면 r 1350에서도 기본 유지")
	check_eq(fast.requested_step(c, 1305.0, fast_v, false, hd), mid, "고속 하강 진입 r ≤ 1308")
	check_eq(fast.requested_step(c, 1456.0, fast_v, false, hd), base, "고속 복귀 r ≥ 1453")
	check_eq(ZoomSteps.speed_shift(0.0), 0.0, "정지 시 이동 0")
	check_eq(ZoomSteps.speed_shift(fast_v), WorldScale.to_px(120.0), "최고 속도 앞당김 120 GDD = 75 px")
	check_eq(ZoomSteps.effective_radius(1290.0, fast_v), 1410.0, "유효 반경은 GDD(render 1290/1410과 같은 단위)")
	check_eq(c.view_height_at_event_horizon, GameData.data.camera.view_height_at_event_horizon * WorldScale.px_per_unit, "참고 시야 높이 ×k")
	# layout: 1920×1080에서 실제 표시 높이
	check_eq(ZoomSteps.layout(near, Vector2i(1920, 1080)).world_size, near, "저고도 표시 480×270 (4배)")
	check_eq(ZoomSteps.layout(base, Vector2i(1920, 1080)).scale, 2, "기본 2배")
	check_eq(ZoomSteps.layout(wide, Vector2i(1920, 1080)).world_size, wide, "전술 1920×1080 (1배)")
	# 쉘터 가시 키 = ceil
	check_eq(PlayerBody.visible_height_of(48.0), 48, "정수 키 그대로")
	check_eq(PlayerBody.visible_height_of(48.01), 49, "48.01 → 49 (정수 게이트 초과 판정과 일치)")
