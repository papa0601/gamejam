class_name ZoomSteps
extends RefCounted

## 연속 시야 목표와 창 크기별 정수 월드 버퍼. 속도는 단계 임계 반경을 앞당긴다.

const PixelWorldView := preload("res://scripts/render/pixel_world_view.gd")
const BASE_BUFFER := Vector2i(480, 270)

var view = PixelWorldView.new()
var max_speed_shift := PhysicsDefaults.SPEED_THRESHOLD_SHIFT

static func speed_shift(speed: float, max_shift := PhysicsDefaults.SPEED_THRESHOLD_SHIFT) -> float:
	var t := clampf(speed / PhysicsDefaults.SPEED_ZOOM_REFERENCE, 0.0, PhysicsDefaults.SPEED_ZOOM_MAX) / PhysicsDefaults.SPEED_ZOOM_MAX
	return t * max_shift

## 창 물리 출력 크기별 버퍼 단계(높이 오름차순).
static func ladder(c: CameraConfig, physical_output: Vector2i) -> Array[Vector2i]:
	return PixelWorldView.step_ladder(physical_output, c.zoom_step_base_height, c.zoom_step_k_factors)

func requested_step(c: CameraConfig, r: float, speed: float, physical_output: Vector2i) -> Vector2i:
	var sizes := ladder(c, physical_output)
	var r_eff := r + WorldScale.to_gdd(speed_shift(speed, max_speed_shift))
	var t := clampf(inverse_lerp(c.zoom_contraction_r_near, c.zoom_contraction_r_far, r_eff), 0.0, 1.0)
	var height := lerpf(sizes.front().y, sizes.back().y, pow(t, c.contraction_curve))
	return view.quantize_step(height, sizes, c.zoom_step_hysteresis)

## 단계 판정용 유효 반경(GDD) = r + 속도 앞당김
static func effective_radius(r: float, speed: float) -> float:
	return r + WorldScale.to_gdd(speed_shift(speed))

## 화면 밖 발판 유입 계산에 사용하는 최대 논리 높이.
static func max_view_height(c: CameraConfig) -> float:
	return c.zoom_step_base_height

## 가장 넓은 시야 크기(논리 px). 폭은 기준 버퍼 화면비(16:9).
static func max_view_size(c: CameraConfig) -> Vector2:
	var h := max_view_height(c)
	return Vector2(h * float(BASE_BUFFER.x) / float(BASE_BUFFER.y), h)

## 실제 배치(창 물리 해상도 기준). world_size.y = 화면에 실제 보이는 월드 높이(1 월드 단위 = 1 논리 px)
static func layout(requested_size: Vector2i, physical_output: Vector2i) -> Dictionary:
	return PixelWorldView.layout(requested_size, physical_output)
