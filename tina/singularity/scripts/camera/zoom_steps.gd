class_name ZoomSteps
extends RefCounted

## 길이 수축 카메라의 "렌더 적용" 쪽: 연속 목표 시야 → 정수 단계(월드 버퍼 크기). 원칙 3: 비정수 재표본화 금지.
## 2026-12-19 개정(오너): 정수 배율 사다리 requested_step(). 단계 = 정수 출력 배율 k, 버퍼 = 창 물리 출력 / k.
##   1080p(base_height 540, 계수 2/1.5/1/0.75/0.5): k 4,3,2,1 → 270,360,540(기본),1080(Z 전술). k 2→1.5 반올림으로 4·3이 겹쳐 4단계.
##   수치는 camera_config.tres zoom_step_*. 가장 넓은 시야 = max_view_height()(1080).
##   WorldDisplay·PolarCamera 모두 requested_step() 사다리를 쓴다. 아래 3단계 설명은 render pixel_world_view의 옛 requested_size() 계약(270 기준, 현재 카메라는 안 씀)이다.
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

# ── 정수 배율 사다리(2026-12-19 오너 결정: 두 구간 모두 3단계) ──────────────────────
## 고도(GDD) → 연속 목표 비율(기준 단계 대비). 가장 좁은 비율(1 / zoom_step_k_factors 최댓값)에서 1.0까지
## zoom_contraction_r_near~far 사이를 contraction_curve로 잇는다. 전술이면 × tactical_view_multiplier.
static func target_ratio(c: CameraConfig, r_gdd: float, is_tactical: bool) -> float:
	var max_factor := 1.0
	for f in c.zoom_step_k_factors:
		max_factor = maxf(max_factor, f)
	var narrow := 1.0 / max_factor
	var t := clampf((r_gdd - c.zoom_contraction_r_near) / (c.zoom_contraction_r_far - c.zoom_contraction_r_near), 0.0, 1.0)
	var ratio := lerpf(narrow, 1.0, pow(t, c.contraction_curve))
	return ratio * (c.tactical_view_multiplier if is_tactical else 1.0)

## 창 물리 출력 크기별 단계 사다리(버퍼 크기, 높이 오름차순)
static func ladder(c: CameraConfig, physical_output: Vector2i) -> Array[Vector2i]:
	return PixelWorldView.step_ladder(physical_output, c.zoom_step_base_height, c.zoom_step_k_factors)

## 연속 목표 높이(버퍼 논리 px) = 목표 비율 × 이 창의 기준 단계 높이
static func target_step_height(c: CameraConfig, r_gdd: float, is_tactical: bool, physical_output: Vector2i) -> float:
	return target_ratio(c, r_gdd, is_tactical) * PixelWorldView.ladder_base_height(physical_output, c.zoom_step_base_height)

## 요청 버퍼 크기(사다리 단계). r = GDD 고도, speed = px/초(속도 앞당김), physical_output = 창 물리 출력 px.
## 히스테리시스 상태는 view가 기억한다. 창 크기·전술이 바뀌면 가장 가까운 단계로 바로 맞춘다.
func requested_step(c: CameraConfig, r: float, speed: float, tactical: bool, physical_output: Vector2i) -> Vector2i:
	var r_eff := r + WorldScale.to_gdd(speed_shift(speed, max_speed_shift))
	return view.quantize_step(target_step_height(c, r_eff, tactical, physical_output),
		ladder(c, physical_output), c.zoom_step_hysteresis, tactical)

## 단계 판정용 유효 반경(GDD) = r + 속도 앞당김
static func effective_radius(r: float, speed: float) -> float:
	return r + WorldScale.to_gdd(speed_shift(speed))

## 사다리에서 가장 넓은 시야 높이(논리 px) = base_height / 최소 계수. 1080p 기준 540 / 0.5 = 1080.
## 창 크기 반올림에 따라 실제 최대 높이는 조금 다를 수 있다(1440p 720 등). 화면 밖 유입 판정 기준.
static func max_view_height(c: CameraConfig) -> float:
	var min_factor := INF
	for f in c.zoom_step_k_factors:
		if f > 0.0:
			min_factor = minf(min_factor, f)
	if min_factor == INF:
		min_factor = 1.0
	return c.zoom_step_base_height / min_factor

## 가장 넓은 시야 크기(논리 px). 폭은 기준 버퍼 화면비(16:9).
static func max_view_size(c: CameraConfig) -> Vector2:
	var h := max_view_height(c)
	return Vector2(h * float(BASE_BUFFER.x) / float(BASE_BUFFER.y), h)

## 실제 배치(창 물리 해상도 기준). world_size.y = 화면에 실제 보이는 월드 높이(1 월드 단위 = 1 논리 px)
static func layout(requested_size: Vector2i, physical_output: Vector2i) -> Dictionary:
	return PixelWorldView.layout(requested_size, physical_output)
