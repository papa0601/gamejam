class_name WorldScale
extends RefCounted

## 월드 스케일 환산 한 곳(horizon-lead 결정 2026-12-19). 담당: hl-physics-engineer.
## 데이터(data/*.tres)의 반경·속도 수치는 GDD 단위 그대로 둔다. 런타임 물리(노드 위치·속도·충돌)는 전부 논리 px.
## 로드 시점에 한 번 x_px = x_gdd * k 로 바꾼다(papa 2.4 환산과 같은 방식). 스프라이트는 1:1 px 그대로.
## k = GravityConfig.world_px_per_unit (data/gravity_config.tres, 0.3125).
##
## 세 가지 척도
##   반경 척도  k: 반경·궤도 길이·속도·가속도·사거리·카메라 임계값. 1 GDD 단위 = k px.
##   캐릭터 척도: 몸 크기에 묶인 값. 데이터에 px로 직접 적는다(플레이어 16×25, 쉘터 H 13~25, 최소 폭 8).
##              papa 값은 PenroseTuning.character_scale(= 25/33)로 바꾼다(hover, pickup, dot_gap).
##   단위 없음: 비율·지수·시간·질량·효율(68%, 0.25s, 90~100% 등)은 그대로.
## papa 반경 척도 값: x_px = x_papa * (R_ERGO_px / papa ERGO) = x_papa * 2.4k (PenroseRules.from_data가 px 중력에서 계산).
##
## 바깥과의 경계(다른 영역 파일을 고치지 않기 위한 약속):
##   EventBus.altitude_changed(r, θ), PlayerBody.r, place_at_polar(r, θ)의 r은 "GDD 고도 단위"다.
##   받는 쪽(progress_tracker, hud, pixel_world_view 1290/1410, debug_playtest, 로그 trigger)이 모두 GDD 데이터와 비교하기 때문.
##   physics 안에서는 to_px()/to_gdd()로 바꿔 쓴다. 위치(position)·velocity·치수는 px.

## 데이터를 못 읽을 때만 쓰는 기본값. 근거: 우주인 25px = 40 GDD, 당시(stage2b) 기본 시야 480×270px = 768×432 GDD.
## 점프 정점(최대 266 GDD = 166px)이 가장 좁은 시야 발 위 178px(0.66×270) 안에 들어오는 상한이 k ≈ 0.66. (보고서 stage2b)
## 2026-12-19 사다리 개정 후 270은 기본이 아니라 가장 좁은 단계(1080p 270/360/540 기본/1080 전술)다.
## 그래서 이 근거는 "가장 좁은 시야에서도 정점이 보인다"로 그대로 성립한다(기본 540이면 발 위 356px로 여유가 더 크다).
## 2026-12-19 오너 피드백 "시야 2배": 1080p 정수 배율은 1 아래로 못 내리므로(원칙 3) 버퍼 사다리 대신 k를 0.625 → 0.3125로 절반.
## 같은 버퍼에 월드(GDD)가 2배 들어온다. 스프라이트·캐릭터 척도 px(플레이어 16×25, 쉘터 H, 발판 그림 폭)는 그대로라
## 월드 대비 캐릭터·발판이 2배 커 보인다(우주인 25px = 80 GDD). 점프 정점 266 GDD = 83px.
const DEFAULT_PX_PER_UNIT := 0.3125

## 키 제한 쉘터(그림 tina/assets/shelter: 바닥·천장 14px, 진입 높이 H 13~25 검증, 폭 W 96~168).
## 충돌선: 바닥 윗면 = 발판 원점(y 0), 천장 아랫면 = y -H. H는 정수 px. 데이터 shelter_clearance(19)가 중심.
## 진입 조건: ceil(키) ≤ H. 웅크림 키 = 25·stretch·0.52 → 들어갈 수 있는 최대 stretch = H/13.
const SHELTER_CLEARANCE_JITTER_PX := 6.0 ## 스폰 H = 데이터 19 ± 6
const SHELTER_CLEARANCE_RANGE_PX := Vector2(13.0, 25.0) ## 그림 검증 범위

## 경량 펜로즈 잔해(그림 debris_light_pickup: 20×20 셀, 불투명 17×14~16, 중심 (10,10)).
## 그림 반경 8 = 17/2 내림. hover/pickup은 PenroseTuning × character_scale을 정수로 반올림(28→21, 32→24).
const DEBRIS_RADIUS_PX := 8.0

static var override_px_per_unit := -1.0 ## 0보다 크면 데이터 대신 이 k(튜닝·하네스용)
static var px_per_unit := DEFAULT_PX_PER_UNIT ## 지금 쓰는 k(px_data가 데이터에서 갱신)
static var _resolved := false
static var _cache_src: GameDataSet
static var _cache_k := -1.0
static var _cache: GameDataSet

## k를 강제로 바꾼다(튜닝·하네스). k <= 0이면 데이터 값으로 돌아간다.
static func set_px_per_unit(value: float) -> void:
	override_px_per_unit = value
	_cache = null
	_resolved = false
	_resolve()

static func _resolve() -> void:
	if _resolved:
		return
	_resolved = true
	if override_px_per_unit > 0.0:
		px_per_unit = override_px_per_unit
		PhysicsDefaults.rescale(px_per_unit)
		return
	px_per_unit = DEFAULT_PX_PER_UNIT
	var tree := Engine.get_main_loop() as SceneTree
	var gd: Node = tree.root.get_node_or_null(^"GameData") if tree != null else null
	var data = gd.get("data") if gd != null else null
	if data != null and data.gravity != null and data.gravity.world_px_per_unit > 0.0:
		px_per_unit = data.gravity.world_px_per_unit
	PhysicsDefaults.rescale(px_per_unit)

## 캐시를 버린다(PhysicsTuning을 바꿔 끼운 테스트·튜닝용)
static func invalidate() -> void:
	_cache = null
	_cache_src = null

static func k() -> float:
	_resolve()
	return px_per_unit

static func to_px(gdd: float) -> float:
	return gdd * k()

static func to_gdd(px: float) -> float:
	return px / k()

static func is_px(data: GameDataSet) -> bool:
	return data != null and data.has_meta(&"px_per_unit")

## GDD 데이터 묶음 → px 런타임 묶음(얕은 복사 + 물리 리소스만 환산본). 같은 원본·k면 캐시를 돌려준다.
## 이미 px 묶음이면 그대로 돌려준다(두 번 환산 방지).
static func px_data(src: GameDataSet) -> GameDataSet:
	if src == null or is_px(src):
		return src
	var kk := DEFAULT_PX_PER_UNIT
	if override_px_per_unit > 0.0:
		kk = override_px_per_unit
	elif src.gravity != null and src.gravity.world_px_per_unit > 0.0:
		kk = src.gravity.world_px_per_unit
	if not _resolved or px_per_unit != kk:
		px_per_unit = kk
		PhysicsDefaults.rescale(kk)
	_resolved = true
	if _cache != null and _cache_src == src and is_equal_approx(_cache_k, kk):
		return _cache
	var out := GameDataSet.new()
	out.gravity = gravity_px(src.gravity, kk)
	out.jump = jump_px(src.jump, kk)
	out.beam = beam_px(src.beam, kk)
	out.penrose = src.penrose # papa_px 원본. PenroseRules.from_data가 px 중력으로 2.4k, character_scale로 캐릭터 값 환산
	out.camera = camera_px(src.camera, kk)
	out.ecology = ecology_px(src.ecology, kk)
	for id in src.platform_types:
		out.platform_types[id] = platform_px(src.platform_types[id], kk)
	out.mass_classes = src.mass_classes
	out.endings = src.endings
	out.logs = src.logs
	out.sprite_sheets = src.sprite_sheets
	out.sprite_animations = src.sprite_animations
	out.credits = src.credits
	out.errors = src.errors
	out.set_meta(&"px_per_unit", kk)
	out.set_meta(&"gdd_source", src)
	_cache_src = src
	_cache_k = kk
	_cache = out
	return out

## 반경 경계·중력 가속도·기준 반경·발판 제거 여유 ×k. 케플러 각속도는 rad/s → k_omega × k^exp 로 같은 각속도 유지
## (여기에 §9-1 orbit_speed_scale만 곱한다. k 환산은 이 파일 한 곳).
static func gravity_px(g: GravityConfig, kk: float) -> GravityConfig:
	var o: GravityConfig = g.duplicate()
	o.r_event_horizon = g.r_event_horizon * kk
	o.r_ergo = g.r_ergo * kk
	o.r_start = g.r_start * kk
	o.r_lower_band_end = g.r_lower_band_end * kk
	o.r_middle_band_end = g.r_middle_band_end * kk
	o.r_target = g.r_target * kk
	o.r_max = g.r_max * kk
	o.base_gravity = g.base_gravity * kk
	o.gravity_reference_r = g.gravity_reference_r * kk
	# §9-1 공전 속도 상향: 전체 각속도 × PhysicsTuning.orbit_speed_scale(차등 지수는 그대로 → 케플러 차등 유지)
	o.kepler_omega_k = g.kepler_omega_k * pow(kk, g.kepler_omega_exponent) * PhysicsTuning.current().orbit_speed_scale
	o.remove_below_eh = g.remove_below_eh * kk
	return o

## 속도·반경 ×k. 플레이어 충돌 크기(player_base_*)와 min_width는 데이터에 px(캐릭터 척도)로 적혀 있어 그대로.
static func jump_px(j: JumpConfig, kk: float) -> JumpConfig:
	var o: JumpConfig = j.duplicate()
	o.base_jump_speed = j.base_jump_speed * kk
	o.fusion_min_relative_speed = j.fusion_min_relative_speed * kk
	o.stretch_start_r = j.stretch_start_r * kk
	o.walk_speed = j.walk_speed * kk
	o.crouch_walk_speed = j.crouch_walk_speed * kk
	o.air_control = j.air_control * kk
	o.jump_tangent_input = j.jump_tangent_input * kk
	o.penrose_tangent_input = j.penrose_tangent_input * kk
	o.shelter_snap_speed = j.shelter_snap_speed * kk
	o.shelter_reject_speed = j.shelter_reject_speed * kk
	return o

## 거리와 가속은 ×k. 에너지, 시간, 감쇠율·배율은 그대로.
static func beam_px(b: BeamSettings, kk: float) -> BeamSettings:
	var o: BeamSettings = b.duplicate()
	o.base_range = b.base_range * kk
	o.air_total_accel = b.air_total_accel * kk
	o.ground_light_accel = b.ground_light_accel * kk
	o.ground_medium_accel = b.ground_medium_accel * kk
	o.ground_heavy_accel = b.ground_heavy_accel * kk
	o.ground_steer_clamp = b.ground_steer_clamp * kk
	o.ground_fusion_pull = b.ground_fusion_pull * kk
	o.aim_min_projection = b.aim_min_projection * kk
	return o

## 길이 수축 참고 시야 높이(GDD 단위로 보이는 월드 높이) ×k → px. 220/420 → 137.5/262.5. 참고 신호 전용(옛 135/270 사다리 기준값, 실제 시야와 무관).
## 속도 줌 기준 속도와 단계 앞당김 ×k(px/s, px). shake_decay는 화면 px라 그대로.
static func camera_px(c: CameraConfig, kk: float) -> CameraConfig:
	var o: CameraConfig = c.duplicate()
	o.view_height_at_event_horizon = c.view_height_at_event_horizon * kk
	o.view_height_at_target = c.view_height_at_target * kk
	o.speed_zoom_reference = c.speed_zoom_reference * kk
	o.speed_threshold_shift = c.speed_threshold_shift * kk
	return o

## 스폰 반경 ×k. 주기·상한·확률·각도는 그대로.
## 외곽 유입 반경은 여기 없다: PlatformField.outer_spawn_offset_px가 PhysicsTuning(GDD)과 카메라 최대 시야(px)로 계산한다.
static func ecology_px(e: EcologyConfig, kk: float) -> EcologyConfig:
	var o: EcologyConfig = e.duplicate()
	o.upstream_spawn_above = e.upstream_spawn_above * kk
	o.upstream_spawn_span = e.upstream_spawn_span * kk
	o.fill_r_min = e.fill_r_min * kk
	o.fill_r_max = e.fill_r_max * kk
	o.fill_r_step = e.fill_r_step * kk
	return o

## 발판: 추락 속도·위성 속도 ×k. 그림 있는 종류의 충돌 폭은 그림 윗면 px(platform_mapping.json).
## 쉘터 폭·두께·진입 높이·지붕은 데이터에 px(그림 기준)로 적혀 있어 그대로.
static func platform_px(d: PlatformTypeDef, kk: float) -> PlatformTypeDef:
	var o: PlatformTypeDef = d.duplicate()
	o.infall_drift = d.infall_drift * kk
	var orbit_scale := PhysicsTuning.current().orbit_speed_scale # 위성 자체 속도도 함께 올린다(§9-1 "모든 플랫폼")
	o.satellite_speed_min = d.satellite_speed_min * kk * orbit_scale
	o.satellite_speed_max = d.satellite_speed_max * kk * orbit_scale
	if d.gimmick != PlatformTypeDef.Gimmick.SHELTER:
		o.default_width = d.default_width * kk # 그림이 없을 때만 쓰임
		o.height = d.height * kk
	return o
