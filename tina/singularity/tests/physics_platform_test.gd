extends "res://tests/support/test_case.gd"

## 발판(RigidBody2D) 궤도·추락, 경량 강착 합성, 파괴 미행성체, 중력총 API, 생태계(외곽 유입·희박대·장시간 발판 수).
## GDD §9-1: R_TARGET 10000, 밀도 45~50%, 다이빙 샤프트, 발판 간 비충돌(합성만 겹침 판정), §9-2 튜토리얼 삼키기.

func _field(seed_value: int) -> PlatformField:
	var f := PlatformField.new()
	f.seed_value = seed_value
	f.setup(GameData.data, null, null)
	return f

func run() -> void:
	var data := WorldScale.px_data(GameData.data) # 런타임 px. 위치 = GDD 값 ×k
	var g := data.gravity
	var f := _field(11)

	# 원칙 1: 발판은 RigidBody2D
	var inner := f.spawn_platform(&"standard_medium", WorldScale.to_px(800.0), 0.0)
	var outer := f.spawn_platform(&"standard_medium", WorldScale.to_px(2500.0), 0.0)
	check(inner is RigidBody2D, "발판은 RigidBody2D")
	check_eq(inner.mass, data.platform_types[&"standard_medium"].mass, "강체 질량 = 데이터 mass")
	var r0_in := inner.orbit_r
	var r0_out := outer.orbit_r
	for i in 600:
		inner.step_orbit(1.0 / 60.0)
		outer.step_orbit(1.0 / 60.0)
	check(inner.orbit_r < r0_in and outer.orbit_r < r0_out, "지속 추락(-r)")
	check(inner.orbit_theta > 0.0 and outer.orbit_theta > 0.0, "순행 공전(+θ)")
	check(inner.orbit_theta > outer.orbit_theta * 2.0, "안쪽일수록 빠름: %.3f vs %.3f" % [inner.orbit_theta, outer.orbit_theta])

	# 중력총 API
	var light := f.spawn_platform(&"standard_light", WorldScale.to_px(1500.0), 0.5)
	check_eq(light.get_mass_class(), &"light", "질량 등급 조회")
	check_eq(light.get_beam_range_multiplier(), 1.35, "경량 중력총 사거리 1.35x 노출")
	check_eq(f.spawn_platform(&"anchor", WorldScale.to_px(1500.0), 1.0).get_beam_range_multiplier(), 1.0, "고중량 사거리 1.0x")
	check(light.get_recoil_shares().is_equal_approx(Vector2(0.85, 0.15)), "경량 공중 반동 85:15")
	var before := light.vr
	light.apply_beam_force(light.radial_unit() * 65.0, 0.1) # 65 / 0.65 * 0.1 = +10
	check_eq(light.vr - before, 10.0, "apply_beam_force: Δv = F/m·dt (반경)")
	light.apply_beam_force_polar(0.0, 6.5, 1.0)
	check_eq(light.vt, 10.0, "apply_beam_force_polar 접선")
	check(not light.has_rider(), "접지 여부(빈 발판)")

	# 보정 4: 경량 2개 충돌 → 중량 1개 강착 합성
	var f2 := _field(12)
	var a := f2.spawn_platform(&"standard_light", WorldScale.to_px(1500.0), 0.0)
	var b := f2.spawn_platform(&"standard_light", WorldScale.to_px(1500.0), 0.01) # 9.4px 떨어짐 < (58+58)/2
	b.vt = -50.0
	var fused := []
	var on_fused := func(result: Node, a_id: int, b_id: int) -> void: fused.append([result, a_id, b_id])
	EventBus.platforms_fused.connect(on_fused)
	f2.check_fusion()
	EventBus.platforms_fused.disconnect(on_fused)
	check_eq(f2.platforms.size(), 1, "합성 후 발판 1개")
	check_eq(a.get_mass_class(), &"medium", "합성 결과 중량")
	check_eq(a.mass, data.platform_types[&"standard_medium"].mass, "합성 결과 질량")
	check_eq(fused.size(), 1, "platforms_fused 신호")
	# 느리면 합성 안 함
	var f3 := _field(13)
	f3.spawn_platform(&"standard_light", WorldScale.to_px(1500.0), 0.0)
	f3.spawn_platform(&"standard_light", WorldScale.to_px(1500.0), 0.01)
	f3.check_fusion()
	check_eq(f3.platforms.size(), 2, "상대 속도 30 이하면 합성 안 함")

	# §9-1 발판 간 충돌 제거: layer/mask가 서로 겹치지 않고, 접지 빔으로 겹쳐도 밀어내지 않는다(강체는 유지)
	var contact_field := _field(19)
	var support := contact_field.spawn_platform(&"anchor", WorldScale.to_px(1500.0), 0.0)
	var pulled := contact_field.spawn_platform(&"standard_medium", support.orbit_r + 5.0, 0.0)
	pulled._ready()
	check(pulled is RigidBody2D and (pulled.collision_layer & pulled.collision_mask) == 0 and pulled.collision_mask == 0, "발판 layer & mask = 0 (발판끼리 충돌 없음)")
	check(pulled.collision_layer != 0, "발판 layer는 유지(빔 조준·플레이어 쪽 판정용)")
	var support_vr := support.vr
	var support_r := support.orbit_r
	var pulled_r := pulled.orbit_r
	pulled.apply_ground_beam_velocity(-pulled.radial_unit() * 20.0)
	contact_field.step(1.0 / 60.0)
	check(pulled.orbit_r < pulled_r and absf(pulled.orbit_r - support.orbit_r) < 10.0, "겹쳐도 분리 응답 없음(빔 방향으로 그대로 이동)")
	check_eq(support.vr, support_vr, "겹친 발판에 반동 없음")
	check(not pulled.ground_beam_pending, "접지 빔 표시는 한 스텝 뒤 지움")
	check(contact_field.platforms.size() == 2, "비경량 겹침은 합성하지 않음")
	_free_field(contact_field)
	# 경량끼리 겹침은 충돌 응답이 아니라 겹침 판정으로 합성(보정 4 유지)
	var f9 := _field(20)
	var la := f9.spawn_platform(&"standard_light", WorldScale.to_px(1500.0), 0.0)
	var lb := f9.spawn_platform(&"standard_light", WorldScale.to_px(1500.0) + 3.0, 0.004)
	la.vr = 60.0
	f9.step(1.0 / 60.0)
	check(f9.platforms.size() == 1 and la.get_mass_class() == &"medium", "경량+경량 겹침 → 중량 1개 합성(step 경로)")
	check(lb.removed, "흡수된 경량 제거")
	_free_field(f9)

	await _check_ecology_density()
	_check_dive_shafts()
	_check_tutorial_swallow()
	_check_free_play_api()

	# 파괴 미행성체: 착지 후 break_delay 뒤 제거
	var f4 := _field(14)
	var rock := f4.spawn_platform(&"planetesimal", WorldScale.to_px(1500.0), 0.0)
	rock.on_landed()
	for i in 30:
		f4.step(1.0 / 60.0)
	check(not rock.removed and f4.platforms.has(rock), "0.5초 뒤에는 남아 있음")
	for i in 8:
		f4.step(1.0 / 60.0)
	check(rock.removed, "break_delay(0.6+) 뒤 부서짐")

	# 희박대 스폰 차단
	var f5 := _field(15)
	var blocked := 0
	for i in 200:
		if f5.choose_type(WorldScale.to_px(2600.0), deg_to_rad(120.0)) == &"":
			blocked += 1
	check_eq(blocked, 200, "외곽 희박대(|θ| 85~155°, r>2250) 스폰 0")
	check(f5.choose_type(WorldScale.to_px(2600.0), deg_to_rad(20.0)) != &"", "희박대 밖은 스폰")
	await _check_upper_influx()

	# 쉘터 진입 높이: 그림 검증 범위 13~25px, 정수, 폭 96~168, 게이트 표시 자식
	var f8 := _field(17)
	var lo := INF
	var hi := -INF
	for i in 60:
		var s := f8.spawn_platform(&"shelter", WorldScale.to_px(1500.0), i * 0.1)
		lo = minf(lo, s.shelter_clearance)
		hi = maxf(hi, s.shelter_clearance)
		check_eq(s.shelter_clearance, roundf(s.shelter_clearance), "쉘터 천장 정수")
	check(lo >= 13.0 and hi <= 25.0 and hi - lo >= 8.0, "쉘터 H 13~25px: %.0f~%.0f" % [lo, hi])
	var sh: OrbitPlatform = f8.platforms[0]
	check(sh.surface_width >= 96.0 and sh.surface_width <= 168.0 and sh.surface_width == roundf(sh.surface_width), "쉘터 폭 정수 96~168: %.0f" % sh.surface_width)
	check_eq(sh.thickness, 14.0, "쉘터 바닥 두께 14px")
	sh._build_children()
	var art := sh.get_node_or_null("ShelterArt") as ShelterAssembly
	check(art != null and art.clearance == int(sh.shelter_clearance) and art.width == int(sh.surface_width), "쉘터 그림(ShelterAssembly) H·W 전달")
	var sections := sh.solid_sections()
	check_eq(sections[0].position.y, 0.0, "쉘터 바닥 윗면 = 원점")
	check_eq(sections[1].end.y, -sh.shelter_clearance, "쉘터 천장 아랫면 = 그림의 개구부 경계")
	_free_field(f8)

	# 생태계: 고정 시드 1분 시뮬레이션. 인위적 리스폰 없이 유입·추락만으로 발판 수 유지
	var f6 := _field(16)
	f6.populate_initial(g.r_start, 0.0)
	var start_count := f6.platforms.size()
	var min_new_r := INF
	var ids_before := {}
	for p in f6.platforms:
		ids_before[p.platform_id] = true
	for i in 3600:
		f6.step(1.0 / 60.0)
		for p in f6.platforms:
			if not ids_before.has(p.platform_id):
				ids_before[p.platform_id] = true
				min_new_r = minf(min_new_r, p.orbit_r) # 처음 나타난 반경 = 유입 반경
	var inner_count := 0
	for p in f6.platforms:
		if p.orbit_r < g.r_lower_band_end:
			inner_count += 1
	check(f6.platforms.size() > start_count * 0.6, "1분 뒤 발판 수 유지: %d → %d" % [start_count, f6.platforms.size()])
	check(f6.platforms.size() <= data.ecology.platform_cap + 10, "발판 수 상한")
	check(inner_count > 20, "하층 발판 공급(안쪽 궤도 수축): %d" % inner_count)
	check(min_new_r > g.r_start, "새 발판은 플레이어(r_start)보다 바깥에서만 유입: 최저 %.0f" % min_new_r)
	_check_outer_spawn_off_screen(data)
	# 재현성
	var f7 := _field(16)
	f7.populate_initial(g.r_start, 0.0)
	check_eq(f7.platforms.size(), start_count, "고정 시드 재현")
	for f_any in [f, f2, f3, f4, f5, f6, f7]:
		_free_field(f_any)

## 원칙 4: 외곽 유입 시작 반경이 가장 넓은 시야(1080p Z 전술 1920×1080, 플레이어 화면 위 66%) 밖.
## 플레이어 반경 R(px)에서 화면 위쪽 모서리 반경 sqrt((R + 0.66·1080)² + 960²)보다 바깥이어야 한다.
func _check_outer_spawn_off_screen(data: GameDataSet) -> void:
	var cam := data.camera
	var t := PhysicsTuning.current()
	check_eq(ZoomSteps.max_view_height(cam), 1080.0, "가장 넓은 시야 높이 1080(base 540 / 0.5)")
	for r_gdd in [700.0, 1150.0, 3000.0, 9000.0]:
		var rp := WorldScale.to_px(r_gdd)
		var corner := Vector2(rp + 0.66 * 1080.0, 960.0).length()
		var top := rp + 0.66 * 1080.0
		var spawn_r := rp + PlatformField.outer_spawn_offset_px(cam, t, rp)
		check(spawn_r > corner and spawn_r > top, "외곽 유입 R %.0f GDD: 시작 %.0fpx > 최대 시야 모서리 %.0fpx" % [r_gdd, spawn_r, corner])

func _check_upper_influx() -> void:
	const DT := 1.0 / 60.0
	var r := WorldScale.to_px(2600.0)
	for degrees in [20.0, 84.9, -84.9, 155.1, -155.1, 179.9]:
		var f := _field(47)
		var theta := deg_to_rad(degrees)
		f._on_altitude_changed(2600.0, theta)
		var interval := f.influx_interval()
		for i in ceili(interval / DT):
			f.step(DT)
		check_eq(f.platforms.size(), 1, "상층 첫 공급 주기: θ=%s" % degrees)
		if not f.platforms.is_empty():
			var p := f.platforms[0]
			var lead := PolarMath.wrap_angle(p.orbit_theta - theta)
			check(p.type_id == &"standard_medium" and absf(lead) < 0.2,
				"착지 예측 각도 근처의 중량 발판: θ=%s lead=%.4f" % [degrees, lead])
			check(not f._is_barren(p.orbit_r, p.orbit_theta), "희박대 경계 바깥 생성: θ=%s" % degrees)
			check(p.orbit_r > r and OrbitalPhysics.speed_to_reach(f.data.gravity, r, p.orbit_r)
				< f.data.jump.base_jump_speed * f.data.jump.min_jump_efficiency, "최저 효율 완충 도약의 반경 범위")
		_free_field(f)

	var barren := _field(47)
	barren._on_altitude_changed(2600.0, deg_to_rad(120.0))
	var rejected := false
	for i in 6:
		var before := barren.platforms.size()
		barren.step(barren.influx_interval())
		if before == barren.platforms.size():
			rejected = true
			check_eq(barren.spawn_timer, barren.influx_interval(), "희박대 후보 실패 시 유입 시한 보존")
	check(rejected, "고정 시드에서 희박대 후보 실패 재현")
	for p in barren.platforms:
		check(not barren._is_barren(p.orbit_r, p.orbit_theta), "r2600 θ120 주변 수직 사다리 차단")
	check(barren.choose_type(barren.data.gravity.r_middle_band_end, deg_to_rad(120.0)) != &"", "희박대 아래 중층 측면 횡단 유지")
	_free_field(barren)

	var full := _field(47)
	var cap := full.data.ecology.platform_cap
	for i in cap:
		full.spawn_platform(&"anchor", r, -1.0)
	full._on_altitude_changed(2600.0, 0.0)
	full.step(full.influx_interval())
	check_eq(full.platforms.size(), cap, "유입 상한 유지")
	check_eq(cap, 340, "발판 수 상한 340 유지")
	check_eq(full.spawn_timer, full.influx_interval(), "상한에서 유입 시한을 소비하지 않음")
	full._on_altitude_changed(2750.0, 0.6)
	full.platforms[0].removed = true
	full.step(DT)
	check_eq(full.platforms.size(), cap, "기존 발판 제거 직후 한 틱 안에 빈 자리 공급")
	var arrived := full.platforms[-1]
	check(arrived.type_id == &"standard_medium" and arrived.orbit_r > WorldScale.to_px(2750.0)
		and absf(arrived.orbit_theta - 0.6) <= 0.2,
		"상한 해제 시 이동 후 플레이어 위치로 공급")
	_free_field(full)

	# 고정 시드 실제 조작 경로(이전 시드 47 착지 실패 재확인): 상층 앵커 위에서 유입을 기다린 뒤 일반 완충 점프로 착지한다.
	# 새 밀도·1.5배 공전·R_TARGET 10000에서 상층 전 구간 표본 고도로 확인한다.
	for alt in [2600.0, 4000.0, 6000.0, 8000.0, 9800.0]:
		for deg in [0.0, 40.0, -60.0]:
			await _check_route(47, alt, deg_to_rad(deg))
	await _check_route(20261219, 2600.0, 0.0)

func _check_route(seed_value: int, alt: float, theta: float) -> void:
	const DT := 1.0 / 60.0
	var route := _field(seed_value)
	var player_scene := load("res://scenes/player/player.tscn") as PackedScene
	var player := player_scene.instantiate() as PlayerBody
	player.auto_input = false
	tree.root.add_child(player)
	player.field = route
	var start := route.spawn_platform(&"anchor", WorldScale.to_px(alt), theta)
	player.place_at_polar(alt + 1.0, theta)
	for i in ceili(route.influx_interval() / DT):
		route._on_altitude_changed(player.r, player.theta)
		route.step(DT)
		player.simulate(DT, {})
	var label := "시드 %d r=%.0f θ=%.0f°" % [seed_value, alt, rad_to_deg(theta)]
	check(player.grounded_platform() == start and route.platforms.size() == 2, "첫 상층 공급 주기 안에 실제 도약 표적 생성: %s (발판 %d)" % [label, route.platforms.size()])
	if player.grounded_platform() == start and route.platforms.size() == 2:
		var destination := route.platforms[-1]
		player.simulate(DT, {"jump_pressed": true})
		for i in ceili(player.data.jump.charge_full_time / DT):
			route.step(DT)
			player.simulate(DT, {"jump_held": true})
		player.simulate(DT, {"jump_released": true})
		for i in 480:
			route.step(DT)
			player.simulate(DT, {})
			if player.grounded_platform() != null:
				break
		# k 0.3125(2026-12-19 시야 2배) 뒤 발판 그림 폭이 월드 대비 2배라, 비행 중 새로 공급된 더 높은 발판에 먼저 걸릴 수 있다. 상승 착지면 통과.
		var landed := player.grounded_platform()
		check(landed == destination or (landed != null and landed != start and landed.orbit_r > start.orbit_r), "기본 완충 점프가 첫 상층 유입 발판(또는 더 높은 발판)에 착지: %s 착지=%s r=%.2f/%.2f θ=%.4f/%.4f" % [
			label, player.grounded_platform(), player.position.length(), destination.orbit_r, player.theta, destination.orbit_theta])
	player.queue_free()
	await tree.process_frame
	_free_field(route)

## §9-1 밀도 45~50%: 같은 시드의 초기 채우기를 이전 설정(밀도 1.0, 이전 채우기 상한 3120)과 같은 구역(680~3120)에서 비교
func _check_ecology_density() -> void:
	var base_tuning := PhysicsTuning.current()
	var old_tuning: PhysicsTuning = base_tuning.duplicate()
	old_tuning.density_scale = 1.0
	old_tuning.dive_shaft_count = 0
	old_tuning.fill_cap_share = 10.0 # 이전에는 초기 채우기 상한이 없었다
	var ratios := []
	for seed_value in [16, 47, 20261219]:
		PhysicsTuning.set_current(old_tuning)
		var old_f := _field(seed_value)
		old_f.populate_initial(old_f.data.gravity.r_start, 0.0)
		var old_count := _count_in(old_f, 680.0, 3120.0)
		PhysicsTuning.set_current(base_tuning)
		var new_f := _field(seed_value)
		new_f.populate_initial(new_f.data.gravity.r_start, 0.0)
		var new_count := _count_in(new_f, 680.0, 3120.0)
		var ratio := float(new_count) / float(old_count)
		ratios.append(ratio)
		check(ratio >= 0.40 and ratio <= 0.55, "초기 밀도 비율 45~50%% 근처(시드 %d): %d/%d = %.3f" % [seed_value, new_count, old_count, ratio])
		check(new_f.platforms.size() <= new_f.data.ecology.platform_cap, "초기 채우기도 340 상한 안: %d" % new_f.platforms.size())
		_free_field(old_f)
		_free_field(new_f)
	var mean: float = (ratios[0] + ratios[1] + ratios[2]) / 3.0
	check(mean >= 0.45 and mean <= 0.50, "초기 밀도 평균 비율 45~50%%: %.3f" % mean)
	check(is_equal_approx(_field_interval(), PhysicsTuning.current().density_scale), "유입 주기 = spawn_interval / density_scale")
	PhysicsTuning.set_current(base_tuning)

func _field_interval() -> float:
	var f := _field(1)
	var v := f.data.ecology.spawn_interval / f.influx_interval()
	_free_field(f)
	return v

func _count_in(f: PlatformField, r_min: float, r_max: float) -> int:
	var n := 0
	for p in f.platforms:
		var r := WorldScale.to_gdd(p.orbit_r)
		if r >= r_min and r <= r_max:
			n += 1
	return n

## 다이빙 샤프트: 시작 직후 샤프트 각도에는 R_ERGO 아래까지 막는 발판이 없다
func _check_dive_shafts() -> void:
	var f := _field(47)
	var g := f.data.gravity
	f.populate_initial(g.r_start, 0.0)
	var centers := f.dive_shaft_centers(0.0)
	check_eq(centers.size(), PhysicsTuning.current().dive_shaft_count, "다이빙 샤프트 수")
	for c in centers:
		var blocked := 0
		for p in f.platforms:
			if p.orbit_r < WorldScale.to_px(PhysicsTuning.current().dive_shaft_r_max) and p.orbit_r > g.r_event_horizon \
					and absf(p.arc_offset_of(c)) < p.surface_width * 0.5 + 8.0:
				blocked += 1
		check_eq(blocked, 0, "샤프트 θ=%.1f°: R_EH까지 수직 통로 비어 있음" % rad_to_deg(c))
	_free_field(f)

## §9-2 튜토리얼 삼키기: 표시한 발판만 공전을 유지한 채 가속 낙하해 R_EH 아래에서 제거, 끝나면 신호
func _check_tutorial_swallow() -> void:
	var f := _field(30)
	var keep := f.spawn_platform(&"anchor", WorldScale.to_px(1500.0), 2.0)
	var tut: Array[OrbitPlatform] = []
	for i in 4:
		var p := f.spawn_platform(&"standard_medium", WorldScale.to_px(1200.0 + 150.0 * i), 0.3 * i)
		f.mark_tutorial(p)
		tut.append(p)
	var done := [false]
	f.tutorial_swallow_finished.connect(func() -> void: done[0] = true)
	check_eq(f.swallow_tutorial_platforms(), 4, "튜토리얼 발판 4개 삼키기 시작")
	var theta0 := tut[0].orbit_theta
	var r0 := tut[0].orbit_r
	f.step(1.0 / 60.0)
	f.step(1.0 / 60.0)
	check(tut[0].orbit_r < r0 and tut[0].orbit_theta > theta0, "안쪽으로 낙하하며 공전 유지(나선)")
	check(tut[0] is RigidBody2D, "삼켜지는 동안에도 강체")
	var steps := 0
	while not done[0] and steps < 60 * 20:
		f.step(1.0 / 60.0)
		steps += 1
	check(done[0], "모두 지평선 아래로 사라지면 tutorial_swallow_finished (%.1fs)" % (steps / 60.0))
	check(tut.all(func(p: OrbitPlatform) -> bool: return p.removed), "튜토리얼 발판 전부 제거")
	check(not keep.removed and f.platforms.has(keep), "일반 발판은 그대로")
	check(steps > 60, "순간 삭제가 아니라 물리적 낙하(1초 이상): %.1fs" % (steps / 60.0))
	_free_field(f)

## §9-2 튜토리얼 → 자유 시점 물리 API: 유입 정지, 코스 고정(삼키면 풀림), 기존 발판을 둔 채 생태계 채우기
func _check_free_play_api() -> void:
	var f := _field(31)
	f.set_influx_enabled(false)
	var course: Array[OrbitPlatform] = []
	for i in 3:
		var p := f.spawn_platform(&"standard_medium", WorldScale.to_px(1300.0 + 60.0 * i), 0.2 * i)
		f.mark_tutorial(p)
		course.append(p)
	f.hold_tutorial_platforms(course)
	var r0 := course[0].orbit_r
	var t0 := course[0].orbit_theta
	for i in 120:
		f.step(1.0 / 60.0)
	check_eq(f.platforms.size(), 3, "유입 정지 중 새 발판 없음")
	check_eq(f.spawn_timer, 0.0, "유입 정지 중 유입 시한 0")
	check(is_equal_approx(course[0].orbit_r, r0) and is_equal_approx(course[0].orbit_theta, t0), "고정 발판은 제자리")
	course[0].vt = 30.0
	f.step(1.0 / 60.0)
	check(course[0].orbit_theta > t0, "고정 발판도 외부 접선 속도는 받음")
	var bridge := f.spawn_platform(&"anchor", WorldScale.to_px(1250.0), 0.0)
	check_eq(f.swallow_tutorial_platforms(), 3, "고정 코스 삼키기 시작")
	check(course.all(func(p: OrbitPlatform) -> bool: return not p.held), "삼키기 시작하면 고정 풀림")
	var start := f.begin_free_play(bridge.orbit_r, bridge.orbit_theta)
	check(start != null and start != bridge and start.type_id == &"anchor", "begin_free_play: 새 시작 앵커 반환")
	check(f.influx_enabled, "begin_free_play 뒤 유입 켜짐")
	check(f.platforms.has(bridge) and course.all(func(p: OrbitPlatform) -> bool: return f.platforms.has(p)), "기존 발판(다리 앵커·삼켜지는 코스) 유지")
	check(f.platforms.size() > 40, "생태계 채움: %d개" % f.platforms.size())
	check(f.debris.size() >= 1 and f.debris.any(func(d: PenroseDebris) -> bool: return d.host.type_id == &"standard_light"), "시작 근처 경량 발판에 잔해")
	_free_field(f)

func _free_field(f: PlatformField) -> void:
	for p in f.platforms:
		if is_instance_valid(p) and not p.is_queued_for_deletion():
			p.free()
	for d in f.debris:
		if is_instance_valid(d):
			d.free()
	f.free()
