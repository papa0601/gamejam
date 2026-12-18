class_name ZoomSteps
extends RefCounted

## 길이 수축 카메라의 "렌더 적용" 쪽: 연속 목표 시야 → 정수 단계(월드 버퍼 크기). 원칙 3: 비정수 재표본화 금지.
## 계약(hl-spaghetti-shader GPU 검증, 2026-12-19): Camera2D.zoom은 항상 1x. 시야는 월드 버퍼 크기 전환으로만 바꾼다.
##   저고도(near) 240×135 / 기본 480×270 / 전술 한 단계 넓게(near 480×270, 기본 960×540).
##   히스테리시스(near 진입 r ≤ 1290, 복귀 r ≥ 1410)는 render의 pixel_world_view.gd가 권위값(읽기만, 고치지 않음).
## physics 쪽 추가: 속도 줌은 "단계 임계값만 앞당김" → pixel_world_view에 넘기는 반경을 속도만큼 올린다(유효 반경).
##   유효 반경 = r + shift(speed), shift 0~120 GDD (HTML speedZoom 비율 clamp(v/1400, 0, 0.12)/0.12 × 120).
##   즉 고속이면 near 진입이 r 1170까지 늦어지고 복귀는 r 1290부터 가능해진다.
## 단위(WorldScale): speed는 px/초(기준 1400 GDD = 875 px/s), speed_shift()는 px(최대 75). r은 GDD 고도이고,
##   pixel_world_view.requested_size도 GDD 반경(1290/1410)을 받으므로 shift를 GDD로 되돌려 더한다.

const PixelWorldView := preload("res://scripts/render/pixel_world_view.gd")
const BASE_BUFFER := Vector2i(480, 270)

var view = PixelWorldView.new()
var max_speed_shift := PhysicsDefaults.SPEED_THRESHOLD_SHIFT

static func speed_shift(speed: float, max_shift := PhysicsDefaults.SPEED_THRESHOLD_SHIFT) -> float:
	var t := clampf(speed / PhysicsDefaults.SPEED_ZOOM_REFERENCE, 0.0, PhysicsDefaults.SPEED_ZOOM_MAX) / PhysicsDefaults.SPEED_ZOOM_MAX
	return t * max_shift

## 요청 버퍼 크기(히스테리시스 상태는 view가 기억)
## r = GDD 고도, speed = px/초
func requested(r: float, speed: float, tactical: bool) -> Vector2i:
	return view.requested_size(r + WorldScale.to_gdd(speed_shift(speed, max_speed_shift)), tactical)

## 단계 판정용 유효 반경(GDD) = r + 속도 앞당김
static func effective_radius(r: float, speed: float) -> float:
	return r + WorldScale.to_gdd(speed_shift(speed))

## 실제 배치(창 물리 해상도 기준). world_size.y = 화면에 실제 보이는 월드 높이(1 월드 단위 = 1 논리 px)
static func layout(requested_size: Vector2i, physical_output: Vector2i) -> Dictionary:
	return PixelWorldView.layout(requested_size, physical_output)

## 낮은 고도(near)인지 = 기본보다 좁은 단계
static func is_near(requested_size: Vector2i, tactical: bool) -> bool:
	return requested_size.y < (BASE_BUFFER.y * 2 if tactical else BASE_BUFFER.y)
