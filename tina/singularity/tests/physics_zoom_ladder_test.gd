extends "res://tests/support/test_case.gd"

## 길이 수축 줌 정수 배율 사다리(2026-12-19 오너 결정: 두 구간 모두 3단계).
## 1080p k 4,3,2,1 (base_height 540, 2026-12-19 오너 시야 확대) / 1440p / 비정수 창 단계표, layout 정수 배율 일치, 고도 스윕 단조성, 히스테리시스 깜빡임 없음,
## Z 전술(×2), 속도 앞당김, 창 크기 변경 시 즉시 재맞춤.

const PixelWorldView := preload("res://scripts/render/pixel_world_view.gd")

func _heights(ladder: Array[Vector2i]) -> Array[int]:
	var out: Array[int] = []
	for v in ladder:
		out.append(v.y)
	return out

func _check_ladder(c: CameraConfig, output: Vector2i, heights: Array[int], ks: Array[int], label: String) -> void:
	var ladder := ZoomSteps.ladder(c, output)
	check_eq(_heights(ladder), heights, "%s 단계 높이" % label)
	for i in mini(ladder.size(), ks.size()):
		var lay := ZoomSteps.layout(ladder[i], output)
		check_eq(lay.scale, ks[i], "%s 단계 %d 정수 배율" % [label, i])
		check_eq(lay.world_size, ladder[i], "%s 단계 %d 버퍼 = 보이는 월드" % [label, i])
		check_eq(ladder[i], output / ks[i], "%s 단계 %d 버퍼 = 출력/k" % [label, i])

func _sweep(c: CameraConfig, output: Vector2i, from_r: float, to_r: float, dr: float, tactical := false) -> Array[int]:
	var s := ZoomSteps.new()
	var seq: Array[int] = []
	var r := from_r
	while (dr < 0.0 and r >= to_r) or (dr > 0.0 and r <= to_r):
		var h := s.requested_step(c, r, 0.0, tactical, output).y
		if seq.is_empty() or seq[-1] != h:
			seq.append(h)
		r += dr
	return seq

func run() -> void:
	var c := WorldScale.px_data(GameData.data).camera # 사다리 필드는 GDD 고도·논리 px라 px_data에서도 그대로
	check(c.validate().is_empty(), "camera_config 검증 통과 %s" % [c.validate()])
	var hd := Vector2i(1920, 1080)
	var qhd := Vector2i(2560, 1440)
	# 단계표
	_check_ladder(c, hd, [270, 360, 540, 1080], [4, 3, 2, 1], "1080p")
	_check_ladder(c, qhd, [240, 288, 480, 720], [6, 5, 3, 2], "1440p")
	_check_ladder(c, Vector2i(1366, 768), [384, 768], [2, 1], "1366×768")
	_check_ladder(c, Vector2i(1473, 810), [202, 270, 405, 810], [4, 3, 2, 1], "1473×810")
	_check_ladder(c, Vector2i(3840, 2160), [270, 360, 540, 720, 1080], [8, 6, 4, 3, 2], "2160p")
	check_eq(PixelWorldView.ladder_base_height(hd, c.zoom_step_base_height), 540, "1080p 기준 단계 540")
	check_eq(PixelWorldView.ladder_base_height(qhd, c.zoom_step_base_height), 480, "1440p 기준 단계 480")

	# 고도 스윕: 내려가면 좁아지고 올라가면 넓어진다. 단조, 단계 건너뜀 없음
	check_eq(_sweep(c, hd, 2500.0, 600.0, -1.0), [540, 360, 270], "1080p 하강 540→360→270")
	check_eq(_sweep(c, hd, 600.0, 2500.0, 1.0), [270, 360, 540], "1080p 상승 270→360→540")
	check_eq(_sweep(c, hd, 2500.0, 600.0, -1.0, true), [1080, 540], "1080p 전술 하강 1080→540")
	check_eq(_sweep(c, qhd, 2500.0, 600.0, -1.0), [480, 288, 240], "1440p 하강")
	check_eq(_sweep(c, qhd, 2500.0, 600.0, -1.0, true), [720, 480], "1440p 전술 하강")

	# 히스테리시스: 경계 근처 왕복에서 깜빡이지 않는다
	var s := ZoomSteps.new()
	var down_edge := -1.0
	var r := 2000.0
	var prev := s.requested_step(c, r, 0.0, false, hd).y
	while r > 600.0:
		r -= 1.0
		var h := s.requested_step(c, r, 0.0, false, hd).y
		if h != prev and down_edge < 0.0:
			down_edge = r
		prev = h
	check(down_edge > 0.0, "하강 경계 찾음 r=%.0f" % down_edge)
	var w := ZoomSteps.new()
	w.requested_step(c, 2000.0, 0.0, false, hd)
	w.requested_step(c, down_edge, 0.0, false, hd) # 경계 넘어 한 단계 좁아짐
	var flips := 0
	var last := w.requested_step(c, down_edge, 0.0, false, hd).y
	for i in 200:
		var jitter := down_edge + (20.0 if i % 2 == 0 else 0.0)
		var h := w.requested_step(c, jitter, 0.0, false, hd).y
		if h != last:
			flips += 1
		last = h
	check_eq(flips, 0, "경계 ±20 왕복 깜빡임 없음")
	# 상승 경계 > 하강 경계 (히스테리시스 띠)
	var u := ZoomSteps.new()
	u.requested_step(c, 600.0, 0.0, false, hd)
	var up_edge := -1.0
	r = 600.0
	prev = 270
	while r < 2500.0 and up_edge < 0.0:
		r += 1.0
		if u.requested_step(c, r, 0.0, false, hd).y != prev:
			up_edge = r
	check(up_edge > 0.0, "상승 경계 찾음 r=%.0f" % up_edge)

	# 이웃 단계 경계: 270↔360 상승 경계와 하강 경계 사이 띠 > 0
	var a := ZoomSteps.new()
	a.requested_step(c, 600.0, 0.0, false, hd)
	var up270 := _edge(a, c, hd, 600.0, 1.0, 270)
	var b := ZoomSteps.new()
	b.requested_step(c, 1300.0, 0.0, false, hd)
	var down360 := _edge(b, c, hd, 1300.0, -1.0, 360)
	check(up270 > down360 + 10.0, "270↔360 히스테리시스 띠 (상승 %.0f > 하강 %.0f)" % [up270, down360])

	# Z 전술: 넓은 쪽(×2), 토글 즉시 가장 가까운 단계
	var z := ZoomSteps.new()
	check_eq(z.requested_step(c, 2000.0, 0.0, false, hd), Vector2i(960, 540), "기본 고고도 960×540")
	check_eq(z.requested_step(c, 2000.0, 0.0, true, hd), Vector2i(1920, 1080), "전술 고고도 1920×1080")
	check_eq(z.requested_step(c, 600.0, 0.0, true, hd), Vector2i(960, 540), "전술 저고도 960×540")
	check_eq(z.requested_step(c, 600.0, 0.0, false, hd), Vector2i(480, 270), "저고도 480×270")
	# 속도 앞당김: 같은 고도에서 고속이면 넓은 단계(또는 같음)
	var fast_v := WorldScale.to_px(1400.0)
	var slow := ZoomSteps.new()
	var fast := ZoomSteps.new()
	var any_wider := false
	for rr in range(700, 2000, 25):
		var hs := slow.requested_step(c, float(rr), 0.0, false, hd).y
		var hf := fast.requested_step(c, float(rr), fast_v, false, hd).y
		check(hf >= hs, "r %d 고속 ≥ 저속" % rr)
		any_wider = any_wider or hf > hs
	check(any_wider, "속도 앞당김이 어떤 고도에서 단계를 넓힘")
	# 창 크기 변경: 히스테리시스 없이 새 사다리의 가장 가까운 단계
	var win := ZoomSteps.new()
	check_eq(win.requested_step(c, 2000.0, 0.0, false, hd).y, 540, "1080p 기준")
	check_eq(win.requested_step(c, 2000.0, 0.0, false, qhd).y, 480, "1440p로 바꾸면 480")

func _edge(s: ZoomSteps, c: CameraConfig, out: Vector2i, from_r: float, dr: float, from_h: int) -> float:
	var r := from_r
	for i in 3000:
		r += dr
		if s.requested_step(c, r, 0.0, false, out).y != from_h:
			return r
	return -1.0
