class_name GravgunGaugeSpec
extends RefCounted

## 커서 원형 에너지 게이지 사양 (GDD §9-4, 2026-12-19). 담당: hl-gravgun-designer. 픽셀 구현: hl-spaghetti-shader.
## 상태는 GravityGun.gauge_state()가 만든다. 셰이더는 그 값만 읽고 규칙을 다시 계산하지 않는다.
## 크기 단위는 HUD 논리 px(480×270 기준, 화면에서 항상 같은 크기). 월드 버퍼 등급(240/480/960)과 무관하다.
## 전체 사양 문서: scripts/gravgun/README.md "커서 원형 게이지".

## 링: 커서 픽셀 중심에서 거리 d(픽셀 중심 간)가 INNER_RADIUS ≤ d < INNER_RADIUS + THICKNESS 인 픽셀.
const INNER_RADIUS := 10
const THICKNESS := 2
## 링 안·밖 경계에 1 논리 px 외곽선(원칙 3).
const OUTLINE_PX := 1
## 채움: 12시에서 시계 방향. 픽셀 각도(12시 기준 시계 방향, 0~TAU)가 ratio × TAU 미만이면 켠다.
## ratio = energy / energy_max (0~1). 표시 값은 보간하지 않는다(게이지 = 실제 에너지).

## 색
const GROUND := Color("#22d3ee") ## 접지: 시안
const AIR := Color("#fb7185") ## 공중(빔 없음): 산호
const AIR_BEAM := Color("#fbbf24") ## 공중 빔 소모 중: 호박
const WARN := Color("#f43f5e") ## 공중 잔량 경고
const OVERHEAT := Color("#fb7185") ## 과열(회복 대기)
const TRACK := Color(0.58, 0.64, 0.72, 0.35) ## 빈 구간
const OUTLINE := Color(0.03, 0.04, 0.09, 0.85)
const FLASH := Color("#f8fafc") ## 착지 즉시 회복 섬광

## 공중 잔량 경고: ratio < WARN_RATIO 이고 공중일 때. 켜진 구간을 WARN ↔ TRACK으로 깜빡인다(raw 시간).
const WARN_RATIO := 0.25
const WARN_BLINK_HZ := 6.0
## 과열: 빈 구간을 2×2 체커보드 디더(TRACK / OVERHEAT 35%)로, 켜진 구간은 OVERHEAT.
## 착지 즉시 회복: 에너지는 그 스텝에 가득(1.0). 표시로는 링 전체를 FLASH로 FLASH_HOLD초 칠한 뒤
## REFILL_SECONDS까지 외곽선을 1 px 바깥으로 넓힌 고리(FLASH, 알파 = 남은 비율)를 그린다.
const FLASH_HOLD := 0.06
const REFILL_SECONDS := 0.18

enum Palette { GROUND_IDLE, GROUND_BEAM, AIR_IDLE, AIR_BEAM, WARN, OVERHEAT }

static func color_for(palette: Palette) -> Color:
	match palette:
		Palette.AIR_IDLE: return AIR
		Palette.AIR_BEAM: return AIR_BEAM
		Palette.WARN: return WARN
		Palette.OVERHEAT: return OVERHEAT
		_: return GROUND

## 픽셀 오프셋(커서 중심 기준, 화면 y 아래)이 링에 속하는지
static func in_ring(offset: Vector2i) -> bool:
	var d := Vector2(offset).length()
	return d >= INNER_RADIUS and d < INNER_RADIUS + THICKNESS

## 링 픽셀이 켜졌는지(12시 시계 방향 채움)
static func is_lit(offset: Vector2i, ratio: float) -> bool:
	if ratio >= 1.0:
		return true
	var angle := fposmod(atan2(float(offset.x), float(-offset.y)), TAU)
	return angle < clampf(ratio, 0.0, 1.0) * TAU

## 경고 깜빡임 위상(켜짐 = true). raw_time은 Engine.time_scale·다이빙 슬로우와 무관한 실시간 초.
static func warn_blink_on(raw_time: float) -> bool:
	return fposmod(raw_time * WARN_BLINK_HZ, 1.0) < 0.5
