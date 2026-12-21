extends RefCounted

## 창 크기별 정수 출력 배율 사다리와 버퍼 배치. 최대 높이 초과분은 비율을 유지하며 여백으로 둔다.

const BASE := Vector2i(480, 270)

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
		var height := maxi(1, mini(out_size.y / k, floori(base_height)))
		var width := maxi(1, mini(out_size.x / k, floori(float(height) * out_size.x / out_size.y)))
		var size := Vector2i(width, height)
		if not ladder.has(size):
			ladder.append(size)
	return ladder

var _step_index := -1
var _step_ladder: Array[Vector2i] = []

## 연속 목표 높이(버퍼 논리 px) → 사다리 단계. 단계마다 히스테리시스:
## 인접 두 단계 높이의 중점 ± hysteresis × (두 높이 차)를 넘어야 옮긴다(경계 깜빡임 방지).
## 사다리(창 크기)가 바뀌면 히스테리시스 없이 가장 가까운 단계로 바로 맞춘다.
func quantize_step(target_height: float, ladder: Array[Vector2i], hysteresis: float) -> Vector2i:
	if ladder.is_empty():
		return BASE
	if _step_index < 0 or ladder != _step_ladder:
		_step_ladder = ladder.duplicate()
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
