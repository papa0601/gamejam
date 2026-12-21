class_name BeamTargeting
extends RefCounted

## 홀드 빔 조준 순수 계산(상태 없음). 담당: hl-gravgun-designer. 기준: 프로토타입 HTML getRangeFor / updateLock / findFusionPartner.
## 모든 거리 = 런타임 논리 px(월드). GDD 단위 값은 WorldScale.to_px()로만 바꾼다.
##
## HTML의 조준 원뿔 수치는 "화면 px"(HTML 카메라 기본 zoom 약 0.84)다. 같은 월드 크기를 유지하도록
## 월드 표시 배율로 화면 px를 버퍼 px로 바꾼다. 표시가 없는 호출에서는 HTML 기본 줌을 기준으로 환산한다.

const HTML_SCREEN_ZOOM := 0.84 ## HTML 기본 카메라 zoom(0.84 - 고도 보정). 화면 px ↔ 월드 단위 환산 기준
const CURSOR_RADIUS_HTML := 110.0 ## 커서 주변 원 안이면 후보
const OUT_OF_RANGE_HINT_HTML := 75.0 ## 사거리 밖 표시 반경
const CONE_MIN_PROJ_HTML := 15.0 ## 조준선 원뿔: 플레이어 앞 최소 거리
const CONE_PAST_CURSOR_HTML := 110.0 ## 조준선 원뿔: 커서 너머 허용 거리
const CONE_HALF_WIDTH_HTML := 60.0 ## 조준선 원뿔: 조준선에서 수직 거리
const LIGHT_SCORE_BIAS := 0.74 ## 경량 우대(점수가 낮을수록 우선)
const OUTWARD_SCORE_BIAS := 0.88 ## 플레이어보다 바깥(+r, 화면 위) 우대
const STICKY_RANGE_SLACK := 1.08 ## 스티키 유예 중 허용 사거리 배율
const FUSION_PARTNER_RADIUS_GDD := 170.0 ## 합성 유도 짝 탐색 반경

## HTML 화면 px → 런타임 px
static func html_screen_to_px(v: float) -> float:
	return WorldScale.to_px(v / HTML_SCREEN_ZOOM)

## 발판별 사거리(px). settings는 WorldScale 런타임 복사본, 경량 1.35x는 mass_balance.csv.
static func range_for(platform: OrbitPlatform, settings: BeamSettings) -> float:
	var mult := platform.get_beam_range_multiplier() if platform != null else 1.0
	return settings.base_range * mult

## 소프트 락온 후보 선택. 반환 {target: OrbitPlatform 또는 null, out_of_range: bool}
## origin = 플레이어(월드 px), aim = 마우스 월드 px, exclude = 지금 서 있는 발판.
static func pick_target(platforms: Array, origin: Vector2, aim: Vector2, exclude: OrbitPlatform, settings: BeamSettings, px_per_screen_px := 0.0) -> Dictionary:
	var ray := aim - origin
	var ray_len := maxf(ray.length(), 0.001)
	var ray_dir := ray / ray_len
	var outward := PolarMath.radial_unit(origin)
	var pixel := px_per_screen_px if px_per_screen_px > 0.0 else html_screen_to_px(1.0)
	var cursor_r := CURSOR_RADIUS_HTML * pixel
	var hint_r := OUT_OF_RANGE_HINT_HTML * pixel
	var min_proj := CONE_MIN_PROJ_HTML * pixel
	var past := CONE_PAST_CURSOR_HTML * pixel
	var half_w := CONE_HALF_WIDTH_HTML * pixel
	var best: OrbitPlatform = null
	var best_score := INF
	var out_of_range := false
	for item in platforms:
		var p := item as OrbitPlatform
		if p == null or not is_instance_valid(p) or p.removed or p == exclude:
			continue
		var pos := p.world_position()
		var c_dist := pos.distance_to(aim)
		if pos.distance_to(origin) > range_for(p, settings):
			if c_dist < hint_r:
				out_of_range = true
			continue
		var v := pos - origin
		var proj := v.dot(ray_dir)
		var perp := absf(v.cross(ray_dir))
		if c_dist > cursor_r and not (proj > min_proj and proj < ray_len + past and perp < half_w):
			continue
		var score := c_dist
		if p.get_mass_class() == &"light":
			score *= LIGHT_SCORE_BIAS
		if v.dot(outward) > 0.0:
			score *= OUTWARD_SCORE_BIAS
		if score < best_score:
			best_score = score
			best = p
	return {"target": best, "out_of_range": out_of_range}

## 경량 합성 짝(일반 경량끼리, 반경 170 GDD 안 가장 가까운 것). 없으면 null
static func fusion_partner(target: OrbitPlatform, platforms: Array) -> OrbitPlatform:
	if target == null or not target.is_fusable():
		return null
	var best: OrbitPlatform = null
	var best_d := WorldScale.to_px(FUSION_PARTNER_RADIUS_GDD)
	var pos := target.world_position()
	for item in platforms:
		var o := item as OrbitPlatform
		if o == null or o == target or not is_instance_valid(o) or not o.is_fusable():
			continue
		var d := o.world_position().distance_to(pos)
		if d < best_d:
			best_d = d
			best = o
	return best

## 0.4초 예상 궤적(고스트 호): 발판의 극좌표 속도 + 지금 걸린 빔 가속(극좌표)을 등가속으로 적분한 점들.
## polar_velocity = (dr/dt, 접선 속도), polar_accel = (반경 가속, 접선 가속). 월드 px 점 배열.
static func ghost_arc(r: float, theta: float, polar_velocity: Vector2, polar_accel: Vector2, seconds: float, samples: int) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var n := maxi(samples, 1)
	for i in n + 1:
		var t := seconds * float(i) / float(n)
		var rr := r + polar_velocity.x * t + 0.5 * polar_accel.x * t * t
		var arc := polar_velocity.y * t + 0.5 * polar_accel.y * t * t
		var th := theta + arc / maxf(r, 1.0)
		pts.append(PolarMath.to_world(rr, th))
	return pts
