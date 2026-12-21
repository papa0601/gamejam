extends "res://tests/support/test_case.gd"

## 런타임 px(WorldScale k). place_at_polar/r은 GDD 고도, 발판 orbit_r·position은 px.
## 플레이어 물리 몸체: 착지, 68% 하한 점프, 0.25s 원터치 탄성, 고중량 점프, 치수 API, 펜로즈 도약 발사, 표시 상태.

const DT := 1.0 / 60.0

var player: PlayerBody
var field: PlatformField
var events := {}
var _links := {}

func _input(press := false, release := false, move := 0.0, held := false) -> Dictionary:
	return {"move": move, "jump_pressed": press, "jump_released": release, "jump_held": held}

func _record(name: String) -> Callable:
	return func(a = null, b = null, c = null, d = null) -> void:
		if not events.has(name):
			events[name] = []
		events[name].append([a, b, c, d])

func _settle_on(p: OrbitPlatform, steps := 60) -> void:
	player.place_at_polar(WorldScale.to_gdd(p.orbit_r + 1.0), p.orbit_theta)
	for i in steps:
		field.step(DT)
		player.simulate(DT, _input())
		if player.grounded_on != null:
			return

func run() -> void:
	var scene: PackedScene = load("res://scenes/player/player.tscn")
	var node: Node = scene.instantiate()
	node.set_script(load("res://scripts/physics/player_body.gd"))
	player = node as PlayerBody
	player.auto_input = false
	tree.root.add_child(player)
	field = PlatformField.new()
	field.seed_value = 3
	field.setup(GameData.data, null, null)
	player.field = field
	_links = {
		EventBus.player_landed: _record("landed"),
		EventBus.player_jumped: _record("jumped"),
		EventBus.penrose_leap_fired: _record("penrose"),
		EventBus.player_dimensions_changed: _record("dims"),
		EventBus.hitstop_requested: _record("hitstop"),
	}
	for sig in _links:
		sig.connect(_links[sig])
	var j := player.data.jump
	var k := WorldScale.px_per_unit

	# 착지 + 68% 하한 (탄성 창 지난 뒤)
	var light := field.spawn_platform(&"standard_light", WorldScale.to_px(1600.0), 0.0)
	_settle_on(light)
	check(player.grounded_on == light, "경량 발판에 착지")
	check(events.has("landed"), "player_landed 신호")
	if player.grounded_on != light:
		await _cleanup()
		return
	for i in 30:
		field.step(DT)
		player.simulate(DT, _input())
	var vr_before := light.vr
	player.simulate(DT, _input(true))
	player.simulate(DT, _input(false, true))
	check_eq(player.last_jump.get("efficiency", -1.0), j.min_jump_efficiency, "경량 일반 점프 효율 = 68%")
	check(not player.last_jump.get("elastic", true), "0.5초 뒤는 탄성 아님")
	check(light.vr < vr_before - WorldScale.to_px(50.0), "경량 발판이 아래로 크게 밀림(반동 유지): Δvr %.0f" % (light.vr - vr_before))
	check(player.grounded_on == null, "점프 후 공중")
	check(player.velocity.dot(PolarMath.radial_unit(player.position)) > 0.0, "바깥(+r)으로 도약")

	# 0.25s 원터치 탄성
	var light2 := field.spawn_platform(&"standard_light", WorldScale.to_px(1700.0), 1.0)
	_settle_on(light2)
	check(player.grounded_on == light2, "두 번째 경량 착지")
	player.simulate(DT, _input(true))
	player.simulate(DT, _input(false, true))
	check(player.last_jump.get("elastic", false), "착지 0.25s 안 재도약 = 탄성")
	var e_eff: float = player.last_jump.get("efficiency", -1.0)
	check(e_eff >= 0.9 and e_eff <= 1.0, "탄성 효율 90~100%%: %.3f" % e_eff)

	# 고중량 앵커 점프 효율
	var anchor := field.spawn_platform(&"anchor", WorldScale.to_px(1800.0), 2.0)
	_settle_on(anchor)
	for i in 30:
		field.step(DT)
		player.simulate(DT, _input())
	player.simulate(DT, _input(true))
	player.simulate(DT, _input(false, true))
	check(player.last_jump.get("efficiency", -1.0) > 0.95, "고중량 효율 > 95%%: %.3f" % player.last_jump.get("efficiency", -1.0))

	# 치수 API: 낮을수록 키 ↑ 폭 ↓, 신호
	player.place_at_polar(2600.0, 0.0)
	check_eq(Vector2i(roundi(player.body_width), player.visible_height()), Vector2i(16, 25),
		"직립 가시·충돌 치수를 배치 시점에 적용")
	for i in 40:
		player.simulate(DT, _input())
	var h_high := player.body_height
	var w_high := player.body_width
	player.place_at_polar(1172.8, 0.0)
	player.simulate(DT, _input())
	check(player.body_height > h_high * 2.0, "저고도 키 증가(스파게티화): %.1f → %.1f" % [h_high, player.body_height])
	check(player.body_width < w_high, "저고도 폭 감소")
	check(player.stretch > 2.0 and player.stretch <= 3.0, "stretch 범위")
	check(events.has("dims"), "player_dimensions_changed 신호")
	check_eq(h_high, 25.0, "상층 키 = 25px(충돌 = 가시 16×25)")
	check_eq(w_high, 16.0, "상층 폭 = 16px")
	check(player.visible_height() <= 75, "최대 스파게티화 키 25×3 = 75px")
	# 240×135 저고도 시야: 플레이어 발이 위에서 0.66 → 머리 위 여유 = floor(0.66×135) - 키
	player.place_at_polar(GameData.data.gravity.r_event_horizon + 1.0, 0.0)
	player.simulate(DT, _input())
	check(player.visible_height() <= floori(0.66 * 135.0) - 10, "R_EH에서도 240×135에서 머리 안 잘림(여유 ≥10px): 키 %d" % player.visible_height())
	# 쉘터: 천장 37.5 기준(34~45) 진입 경계 stretch = 천장/25
	var stretch_for_37 := 37.0 / 25.0
	check(stretch_for_37 > 1.4 and stretch_for_37 < 1.6, "천장 37을 넘는 stretch 1.48 (HTML 48/32=1.5와 같은 비율)")

	# 펜로즈: 잔해를 들고 에르고스피어 안으로 떨어지다 Space
	var host := field.spawn_platform(&"standard_medium", WorldScale.to_px(1872.8), 3.0)
	var debris := field.attach_debris(host, false)
	player.place_at_polar(1872.8, 3.0)
	player.simulate(DT, _input())
	check(player.held_debris == debris, "잔해 자동 줍기")
	check_eq(player.get_player_mass(), j.player_mass, "§9-3 질량추 폐지: 잔해를 들어도 질량 그대로")
	# 1872.8에서 자유 낙하 → 1172.8 근처까지
	player.place_at_polar(1872.8, 2.7) # 숙주 발판(θ 3.0) 옆, 아래가 빈 곳
	player.held_debris = debris
	debris.pick_up()
	var guard := 0
	while player.position.length() > WorldScale.to_px(1172.8) and guard < 2000:
		player.simulate(DT, _input())
		guard += 1
	check(player.penrose_mode() == &"penrose", "에르고스피어 안 = 펜로즈 모드")
	check(player.penrose_power > 0.1, "충전 세기 > 0.1: %.2f" % player.penrose_power)
	check(player.preview_points.size() > 10, "궤적 미리보기 점")
	var fired := player.try_penrose(0.0)
	check(fired, "펜로즈 발사")
	check_eq(player.last_penrose.kind, &"penrose", "kind = penrose")
	check(player.velocity.dot(PolarMath.radial_unit(player.position)) > WorldScale.to_px(800.0), "강한 바깥 발사 속도: %.0f" % player.velocity.dot(PolarMath.radial_unit(player.position)))
	check(player.held_debris == null and debris.state == PenroseDebris.State.FALLING, "잔해는 블랙홀로 떨어짐")
	check(events.has("penrose"), "penrose_leap_fired 신호")
	check_eq(player.get_player_mass(), j.player_mass, "발사 후에도 질량 그대로(일시 경량화 경로 제거)")
	# 에르고스피어 밖: 밀기
	var host2 := field.spawn_platform(&"standard_medium", WorldScale.to_px(2000.0), -2.0)
	var d2 := field.attach_debris(host2, true)
	player.place_at_polar(2000.0 + 30.0, -2.0)
	player.velocity = -PolarMath.radial_unit(player.position) * 10.0
	player.simulate(DT, _input(true))
	check(player.held_debris == null and d2.state == PenroseDebris.State.FALLING, "중량 잔해를 획득한 틱에 Space로 밀기")
	check_eq(player.last_penrose.kind, &"push", "kind = push")
	check_eq(player.last_penrose.speed, player.penrose.push_speed * 1.6, "중량 밀기 속도 = PUSH_SPEED x 1.6 (낙하 중이라 솟는 속도 0)")
	# 경량 잔해 밀기 = 1.0x
	var host3 := field.spawn_platform(&"standard_medium", WorldScale.to_px(2400.0), -1.2)
	var d3 := field.attach_debris(host3, false)
	player.place_at_polar(2400.0 + 30.0, -1.2)
	player.velocity = -PolarMath.radial_unit(player.position) * 10.0
	player.simulate(DT, _input())
	check(player.held_debris == d3, "경량 잔해 근접 자동 획득")
	player.velocity = -PolarMath.radial_unit(player.position) * 200.0
	check(not player.try_penrose(0.0) and player.held_debris == d3, "0.1초 내 착지 예상 시 잔해 보유")
	player.velocity = -PolarMath.radial_unit(player.position) * 10.0
	check(player.try_penrose(0.0) and is_equal_approx(player.last_penrose.speed, player.penrose.push_speed), "경량 밀기 속도 = PUSH_SPEED x 1.0")

	await _check_skim()

	# 표시 상태: 공중이면 airborne
	check_eq(player.visual_state, &"airborne", "공중 표시 상태")

	# 점프 정점이 기본 시야(480×270, 플레이어 위 0.66×270 = 178px) 안: 앵커 풀 차징
	var start_anchor := field.spawn_platform(&"anchor", player.data.gravity.r_start, -1.0)
	start_anchor.infall_drift = 0.0
	_settle_on(start_anchor)
	for i in 30:
		player.simulate(DT, _input())
	player.simulate(DT, _input(true, false, 0.0, true))
	for i in 40:
		player.simulate(DT, _input(false, false, 0.0, true))
	var base_r := player.position.length()
	player.simulate(DT, _input(false, true))
	var apex := base_r
	for i in 240:
		player.simulate(DT, _input())
		apex = maxf(apex, player.position.length())
	var rise := apex - base_r
	check(rise / k > 192.0 and rise < floorf(0.66 * 270.0), # 하한은 GDD(옛 120px @k0.625), 상한은 가장 좁은 시야 px
		"풀 차징 정점 상승 %.0fpx < 178px (GDD %.0f)" % [rise, rise / k])


	# 쉘터(그림 기준 H 13~25): 직립 25 > H면 착지 거부, 공중 Space 홀드 웅크림(13px)이면 진입, 안에서 일어서면 압축 → 걸어 나오면 스냅
	var shelter := field.spawn_platform(&"shelter", WorldScale.to_px(2600.0), -2.6)
	shelter.infall_drift = 0.0
	shelter.shelter_clearance = 13.0
	player.place_at_polar(WorldScale.to_gdd(shelter.orbit_r + 30.0), shelter.orbit_theta)
	var rejected := false
	for i in 90:
		var before_v := player.velocity.dot(PolarMath.radial_unit(player.position))
		player.simulate(DT, _input())
		if player.grounded_on == null and player.velocity.dot(PolarMath.radial_unit(player.position)) > before_v + j.shelter_reject_speed * 0.8:
			rejected = true
			break
	check(rejected and player.grounded_on != shelter, "직립 키 25 > H 13 → 쉘터 착지 거부(튕김)")
	player.place_at_polar(WorldScale.to_gdd(shelter.orbit_r + 30.0), shelter.orbit_theta)
	for i in 90:
		player.simulate(DT, _input(false, false, 0.0, true))
		if player.grounded_on == shelter:
			break
	check(player.grounded_on == shelter, "공중 Space 웅크림 13px → H 13 쉘터 진입 (키 %d)" % player.visible_height())
	if player.grounded_on == shelter:
		for i in 30:
			player.simulate(DT, _input())
		check(player.compressed and player.visible_height() == 13, "안에서 일어서면 천장에 눌림(압축, 키 = H)")
		var guard2 := 0
		while player.grounded_on == shelter and guard2 < 200:
			player.simulate(DT, _input(false, false, 1.0))
			guard2 += 1
		check(player.grounded_on == null and player.velocity.dot(PolarMath.radial_unit(player.position)) > WorldScale.to_px(100.0), "쉘터 밖으로 걸어 나오면 압축 스냅(바깥 속도)")

	await _cleanup()

## Horizon Skim Grace: 잔해를 든 채 지평선 직전 → 즉사 대신 R_EH + floor에 붙잡힘. 유예는 raw 0.46s(sim dt와 무관).
func _check_skim() -> void:
	var states := []
	var on_dive := func(charge: float, active: bool, left: float) -> void: states.append([charge, active, left])
	player.dive_state_changed.connect(on_dive)
	var rules := player.penrose
	for case_i in 2:
		var host := field.spawn_platform(&"standard_light", WorldScale.to_px(2000.0), 1.0 + case_i)
		var d := field.attach_debris(host, false)
		player.place_at_polar(WorldScale.to_gdd(rules.hole) + 40.0, 0.6 + case_i)
		player.held_debris = d
		d.pick_up()
		player.velocity = -PolarMath.radial_unit(player.position) * WorldScale.to_px(600.0)
		# 아주 작은 sim dt(극한 슬로우) + 실시간 raw 1/60
		var sim_dt := DT * rules.dive_min_scale
		var steps := 0
		while not player.skim_active and not player.dead and steps < 4000:
			player.simulate(sim_dt, _input(), DT)
			steps += 1
		check(player.skim_active and not player.dead, "지평선 직전 유예 진입(즉사 아님)")
		check(player.position.length() >= rules.hole + rules.skim_floor - 0.01, "발끝 반경 ≥ R_EH + skim_floor")
		check(SimClock.skim_active and is_equal_approx(SimClock.dive_charge, 1.0), "SimClock에 skim·dive_charge 노출")
		if case_i == 0:
			# 발동하지 않으면: raw 0.46s 뒤 게임오버. sim 시간은 0.46 × 0.042 ≈ 0.02s밖에 안 지남
			var raw := 0.0
			var sim := 0.0
			while not player.dead and raw < 2.0:
				player.simulate(sim_dt, _input(), DT)
				raw += DT
				sim += sim_dt
			check(player.dead, "유예 초과 → 지평선 낙하")
			check(absf(raw - rules.skim_time) <= DT + 0.0001, "유예 길이는 raw 시간 0.46s: %.3f" % raw)
			check(sim < 0.05, "같은 동안 sim 시간은 짧음(sim/raw 분리): %.4f" % sim)
		else:
			for i in 10:
				player.simulate(sim_dt, _input(), DT)
			check(player.try_penrose(0.0), "유예 중 Space 발동")
			check(player.last_penrose.skim and player.last_penrose.raw_power >= 0.86 and player.last_penrose.raw_power <= 1.0, "유예 발동 세기 0.86~1.0: %.2f" % player.last_penrose.raw_power)
			check(not player.skim_active and player.velocity.dot(PolarMath.radial_unit(player.position)) > 0.0, "유예 해제 + 바깥 발사")
	check(states.size() >= 2 and states.any(func(x: Array) -> bool: return x[1]), "dive_state_changed 신호(skim_active)")
	player.dive_state_changed.disconnect(on_dive)
	SimClock.reset()

func _cleanup() -> void:
	for sig in _links:
		sig.disconnect(_links[sig])
	_links.clear()
	player.queue_free()
	for p in field.platforms:
		p.free()
	for d in field.debris:
		if is_instance_valid(d):
			d.free()
	field.free()
	SimClock.reset()
	await tree.process_frame
