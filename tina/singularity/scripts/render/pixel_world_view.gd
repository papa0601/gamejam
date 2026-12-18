extends RefCounted

## 월드 버퍼 크기 정책. 두 가지 API:
##   requested_size(radius, tactical): 옛 3단계(240×135/480×270/960×540, 1350±60, 270 기준). 지금 카메라 사다리와 무관한 기존 계약.
##   step_ladder()/quantize_step(): 정수 배율 사다리(창 크기별 k). 카메라(ZoomSteps)가 쓴다. WorldDisplay 전환은 architect 몫.

const BASE := Vector2i(480, 270)

var _near := false
var _initialized := false
var _lower_boundary_px := 1350.0
var _hysteresis_px := 60.0

## Physics provides the boundary and half-band in runtime pixels.
func configure_zoom_thresholds(lower_boundary_px: float, hysteresis_px: float) -> void:
	_lower_boundary_px = lower_boundary_px
	_hysteresis_px = hysteresis_px
	_initialized = false

## Without configuration, callers use GDD altitude and the legacy 1350 ± 60
## thresholds. After configuration, pass the same runtime units as the thresholds.
## The returned world buffer size is always in logical pixels.
func requested_size(radius: float, tactical: bool) -> Vector2i:
	if not _initialized:
		_near = radius < _lower_boundary_px
		_initialized = true
	elif _near and radius >= _lower_boundary_px + _hysteresis_px:
		_near = false
	elif not _near and radius <= _lower_boundary_px - _hysteresis_px:
		_near = true
	if _near:
		return BASE if tactical else Vector2i(240, 135)
	return BASE * 2 if tactical else BASE

# ── 정수 배율 단계 사다리 (2026-12-19 오너 결정: 두 구간 모두 3단계) ──────────────
## 단계 = 정수 출력 배율 k. 월드 버퍼 = 물리 출력 / k (나머지 px는 layout()이 여백으로 처리).
## 기준 단계 k_b = round(출력 높이 / base_height), 각 계수 f에 대해 k = round(k_b × f) (반올림은 0.5에서 올림).
## 1080p, base 540(camera_config), 계수 [2, 1.5, 1, 0.75, 0.5] → k_b 2 → k 4,3(2.5 올림),2,2(1.5 올림),1 → 합쳐 k 4,3,2,1
##   → 높이 270,360,540(기본),1080(Z 전술). (옛 base 270이면 k 8,6,4,3,2 → 135~540)
## 같은 k는 하나로 합친다(작은 창에서는 단계 수가 줄어든다). 결과는 높이 오름차순.
static func step_ladder(output: Vector2i, base_height: float, k_factors: PackedFloat32Array) -> Array[Vector2i]:
	var out_size := Vector2i(maxi(1, output.x), maxi(1, output.y))
	var base_k := maxi(1, roundi(out_size.y / maxf(1.0, base_height)))
	var ks: Array[int] = []
	for f in k_factors:
		if f <= 0.0:
			continue
		var k := maxi(1, roundi(base_k * f))
		if not ks.has(k):
			ks.append(k)
	ks.sort()
	ks.reverse() # 큰 k(좁은 시야) 먼저 → 높이 오름차순
	var ladder: Array[Vector2i] = []
	for k in ks:
		ladder.append(Vector2i(maxi(1, floori(float(out_size.x) / k)), maxi(1, floori(float(out_size.y) / k))))
	return ladder

## 사다리에서 기준 단계(비율 1, k = k_b)의 버퍼 높이
static func ladder_base_height(output: Vector2i, base_height: float) -> int:
	var base_k := maxi(1, roundi(maxi(1, output.y) / maxf(1.0, base_height)))
	return maxi(1, floori(float(maxi(1, output.y)) / base_k))

var _step_index := -1
var _step_ladder: Array[Vector2i] = []
var _step_tactical := false

## 연속 목표 높이(버퍼 논리 px) → 사다리 단계. 단계마다 히스테리시스:
## 인접 두 단계 높이의 중점 ± hysteresis × (두 높이 차)를 넘어야 옮긴다(경계 깜빡임 방지).
## 사다리(창 크기)나 전술 여부가 바뀌면 히스테리시스 없이 가장 가까운 단계로 바로 맞춘다.
func quantize_step(target_height: float, ladder: Array[Vector2i], hysteresis: float, tactical := false) -> Vector2i:
	if ladder.is_empty():
		return BASE
	if _step_index < 0 or ladder != _step_ladder or tactical != _step_tactical:
		_step_ladder = ladder.duplicate()
		_step_tactical = tactical
		_step_index = nearest_step(target_height, ladder)
		return ladder[_step_index]
	while _step_index < ladder.size() - 1:
		var lo := float(ladder[_step_index].y)
		var hi := float(ladder[_step_index + 1].y)
		if target_height >= (lo + hi) * 0.5 + hysteresis * (hi - lo):
			_step_index += 1
		else:
			break
	while _step_index > 0:
		var lo := float(ladder[_step_index - 1].y)
		var hi := float(ladder[_step_index].y)
		if target_height <= (lo + hi) * 0.5 - hysteresis * (hi - lo):
			_step_index -= 1
		else:
			break
	return ladder[_step_index]

static func nearest_step(target_height: float, ladder: Array[Vector2i]) -> int:
	var best := 0
	for i in ladder.size():
		if absf(ladder[i].y - target_height) < absf(ladder[best].y - target_height):
			best = i
	return best

func reset_step() -> void:
	_step_index = -1

## Control/TextureRect placement is in physical pixels. Center unscaled pixels
## in small windows and crop the available world span instead of downsampling.
static func layout(requested: Vector2i, output: Vector2i) -> Dictionary:
	var scale_factor := maxi(1, floori(minf(float(output.x) / requested.x, float(output.y) / requested.y)))
	var world := Vector2i(
		clampi(floori(float(output.x) / scale_factor), 1, requested.x),
		clampi(floori(float(output.y) / scale_factor), 1, requested.y)
	)
	var content := world * scale_factor
	return {"world_size": world, "scale": scale_factor, "rect": Rect2i(Vector2i((output - content) / 2.0), content)}
