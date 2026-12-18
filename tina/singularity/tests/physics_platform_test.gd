extends "res://tests/support/test_case.gd"

## 발판(RigidBody2D) 궤도·추락, 경량 강착 합성, 파괴 미행성체, 중력총 API, 생태계(외곽 유입·희박대·장시간 발판 수).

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

	# 접지 빔으로 당긴 발판만 분리하고 지지 발판에는 반동을 주지 않는다.
	var contact_field := _field(19)
	var support := contact_field.spawn_platform(&"anchor", WorldScale.to_px(1500.0), 0.0)
	var pulled := contact_field.spawn_platform(&"standard_medium", support.orbit_r + 5.0, 0.0)
	var support_vr := support.vr
	pulled.apply_ground_beam_velocity(-pulled.radial_unit() * 20.0)
	contact_field.step(1.0 / 60.0)
	check_eq(PlatformField._section_separation(pulled, pulled.solid_sections()[0], support, support.solid_sections()[0]),
		Vector2.ZERO, "접지 빔 대상과 지지 발판의 충돌 사각형 분리")
	check_eq(support.vr, support_vr, "겹침 해결은 지지 발판에 반동을 주지 않음")
	_free_field(contact_field)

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
	# 재현성
	var f7 := _field(16)
	f7.populate_initial(g.r_start, 0.0)
	check_eq(f7.platforms.size(), start_count, "고정 시드 재현")
	for f_any in [f, f2, f3, f4, f5, f6, f7]:
		_free_field(f_any)

func _check_upper_influx() -> void:
	const DT := 1.0 / 60.0
	var r := WorldScale.to_px(2600.0)
	for degrees in [20.0, 84.9, -84.9, 155.1, -155.1, 179.9]:
		var f := _field(47)
		var theta := deg_to_rad(degrees)
		f._on_altitude_changed(2600.0, theta)
		var interval := f.data.ecology.spawn_interval
		for i in ceili(interval / DT):
			f.step(DT)
		check_eq(f.platforms.size(), 1, "상층 첫 공급 주기: θ=%s" % degrees)
		if not f.platforms.is_empty():
			var p := f.platforms[0]
			var lead := PolarMath.wrap_angle(p.orbit_theta - theta)
			var phase := OrbitalPhysics.kepler_omega(f.data.gravity, p.orbit_r) * interval
			check(p.type_id == &"standard_medium" and lead > 0.0 and lead <= phase + 0.00001,
				"순행 1주기 각도 안에 착지 가능한 중량 발판: θ=%s" % degrees)
			check(not f._is_barren(p.orbit_r, p.orbit_theta), "희박대 경계 바깥 생성: θ=%s" % degrees)
			check(p.orbit_r > r and OrbitalPhysics.speed_to_reach(f.data.gravity, r, p.orbit_r)
				< f.data.jump.base_jump_speed * f.data.jump.min_jump_efficiency, "최저 효율 완충 도약의 반경 범위")
		_free_field(f)

	var barren := _field(47)
	barren._on_altitude_changed(2600.0, deg_to_rad(120.0))
	var rejected := false
	for i in 6:
		var before := barren.platforms.size()
		barren.step(barren.data.ecology.spawn_interval)
		if before == barren.platforms.size():
			rejected = true
			check_eq(barren.spawn_timer, barren.data.ecology.spawn_interval, "희박대 후보 실패 시 유입 시한 보존")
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
	full.step(full.data.ecology.spawn_interval)
	check_eq(full.platforms.size(), cap, "유입 상한 유지")
	check_eq(full.spawn_timer, full.data.ecology.spawn_interval, "상한에서 유입 시한을 소비하지 않음")
	full._on_altitude_changed(2750.0, 0.6)
	full.platforms[0].removed = true
	full.step(DT)
	check_eq(full.platforms.size(), cap, "기존 발판 제거 직후 한 틱 안에 빈 자리 공급")
	var arrived := full.platforms[-1]
	check(arrived.type_id == &"standard_medium" and arrived.orbit_r > WorldScale.to_px(2750.0)
		and PolarMath.wrap_angle(arrived.orbit_theta - 0.6) > 0.0 and absf(arrived.orbit_theta - 0.6) <= 0.04,
		"상한 해제 시 이동 후 플레이어 위치로 공급")
	_free_field(full)

	# 고정 시드 실제 조작 경로: 상층 앵커 위에서 유입을 기다린 뒤 일반 완충 점프로 착지한다.
	var route := _field(47)
	var player_scene := load("res://scenes/player/player.tscn") as PackedScene
	var player := player_scene.instantiate() as PlayerBody
	player.auto_input = false
	tree.root.add_child(player)
	player.field = route
	var start := route.spawn_platform(&"anchor", r, 0.0)
	player.place_at_polar(2601.0, 0.0)
	for i in ceili(route.data.ecology.spawn_interval / DT):
		route._on_altitude_changed(player.r, player.theta)
		route.step(DT)
		player.simulate(DT, {})
	check(player.grounded_platform() == start and route.platforms.size() == 2, "첫 상층 공급 주기 안에 실제 도약 표적 생성")
	if player.grounded_platform() == start and route.platforms.size() == 2:
		var destination := route.platforms[-1]
		player.simulate(DT, {"jump_pressed": true})
		for i in ceili(player.data.jump.charge_full_time / DT):
			route.step(DT)
			player.simulate(DT, {"jump_held": true})
		player.simulate(DT, {"jump_released": true})
		for i in 240:
			route.step(DT)
			player.simulate(DT, {})
			if player.grounded_platform() != null:
				break
		check(player.grounded_platform() == destination, "기본 완충 점프가 첫 상층 유입 발판에 착지: 착지=%s 표적=%s r=%.2f/%.2f θ=%.4f/%.4f" % [
			player.grounded_platform(), destination, player.position.length(), destination.orbit_r, player.theta, destination.orbit_theta])
	player.queue_free()
	await tree.process_frame
	_free_field(route)

func _free_field(f: PlatformField) -> void:
	for p in f.platforms:
		if is_instance_valid(p) and not p.is_queued_for_deletion():
			p.free()
	for d in f.debris:
		if is_instance_valid(d):
			d.free()
	f.free()
