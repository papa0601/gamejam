extends "res://tests/support/test_case.gd"

## 길이 수축 줌 정수 배율 사다리와 기본 540px 시야.
## 정수 배율, 창 크기 대응, 고도 스윕과 히스테리시스.

func run() -> void:
	var config := GameData.data.camera
	var hd := Vector2i(1920, 1080)
	check_eq(ZoomSteps.ladder(config, hd), [Vector2i(480, 270), Vector2i(640, 360), Vector2i(960, 540)], "1080p 버퍼")
	check_eq(ZoomSteps.layout(Vector2i(960, 540), hd).rect, Rect2i(0, 0, 1920, 1080), "2배 기본 시야")
	for output in [Vector2i(2560, 1440), Vector2i(1366, 768), Vector2i(800, 450)]:
		var steps := ZoomSteps.new()
		var previous := 0
		for r in range(1100, 2401, 50):
			var size := steps.requested_step(config, float(r), 0.0, output)
			check(size.y >= previous, "상승 시 단조 %s" % output)
			previous = size.y
			var layout := ZoomSteps.layout(size, output)
			check_eq(layout.rect.size, size * layout.scale, "정수 배율 %s" % output)
	var near := Vector2i(480, 270)
	var mid := Vector2i(640, 360)
	var cutoff := config.zoom_contraction_r_near + pow(1.0 / 6.0, 1.0 / config.contraction_curve) * (config.zoom_contraction_r_far - config.zoom_contraction_r_near)
	var steps := ZoomSteps.new()
	steps.requested_step(config, 1100.0, 0.0, hd)
	check_eq(steps.requested_step(config, cutoff, 0.0, hd), near, "좁은 쪽에서 중점 통과를 유예")
	check_eq(steps.requested_step(config, 1700.0, 0.0, hd), mid, "상승 임계 통과")
	check_eq(steps.requested_step(config, cutoff, 0.0, hd), mid, "내려와도 같은 중점에서 단계 유지")
	check_eq(steps.requested_step(config, 1100.0, 0.0, hd), near, "하강 임계 통과")
