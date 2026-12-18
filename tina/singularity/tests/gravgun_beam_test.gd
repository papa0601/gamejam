extends "res://tests/support/test_case.gd"

## 중력총 방안 B: 사거리(경량 1.35x), 소프트 락온 + 스티키 0.14s, 테더 1.25x, 접지 반동 0%, 공중 질량 편향 반동
## (85:15 / 50:50 / 10:90), Catch Brake, 궤도 브레이크, 에너지(공중 소모·접지 회복·과열), 버튼 해제 즉시 힘 종료, 고스트 호, 커서 상태.
## 거리 = 런타임 px. place_at_polar은 GDD 고도, 발판 orbit_r은 px.

const DT := 1.0 / 60.0

var player: PlayerBody
var field: PlatformField
var gun: GravityGun
var s: BeamSettings
var events := {}

func _record(name: String) -> Callable:
	return func(a = null, b = null, c = null) -> void:
		if not events.has(name):
			events[name] = []
		events[name].append([a, b, c])

func _in(repel := false, attract := false, aim := Vector2.ZERO) -> Dictionary:
	return {"repel": repel, "attract": attract, "aim": aim}

func _settle_on(p: OrbitPlatform, steps := 90) -> void:
	player.place_at_polar(WorldScale.to_gdd(p.orbit_r + 1.0), p.orbit_theta)
	for i in steps:
		field.step(DT)
		player.simulate(DT, {"move": 0.0})
		if player.grounded_on != null:
			return

## 플레이어를 공중(접지·코요테 없음)에 정지 상태로 둔다
func _float_at(r_px: float, theta: float) -> void:
	player.place_at_polar(WorldScale.to_gdd(r_px), theta)
	player.velocity = Vector2.ZERO

func _reset_gun() -> void:
	gun.simulate(DT, _in()) # 래치 해제
	gun.energy = s.energy_max
	gun.overheated = false
	gun.hovered = null
	gun.sticky_timer = 0.0

func _clear_platforms() -> void:
	if player.grounded_on != null: # 서 있는 발판을 먼저 비운다(표시 노드가 해제된 발판을 읽지 않게)
		_float_at(player.position.length(), player.theta)
	for p in field.get_platforms().duplicate():
		field.platforms.erase(p)
		p.free()

func run() -> void:
	var node: Node = load("res://scenes/player/player.tscn").instantiate()
	node.set_script(load("res://scripts/physics/player_body.gd"))
	player = node as PlayerBody
	player.auto_input = false
	tree.root.add_child(player)
	field = PlatformField.new()
	field.seed_value = 7
	field.setup(GameData.data, null, null)
	player.field = field
	gun = GravityGun.new()
	gun.auto_input = false
	gun.setup(player, field)
	tree.root.add_child(gun)
	s = gun.settings
	var links := {
		EventBus.beam_started: _record("started"),
		EventBus.beam_ended: _record("ended"),
		EventBus.beam_lock_changed: _record("lock"),
		EventBus.beam_energy_changed: _record("energy"),
	}
	for sig in links:
		sig.connect(links[sig])

	# ── 수치 출처 ──
	check_eq(GameData.data.beam.base_range, 520.0, "GUN_BASE_RANGE 520 GDD (settings.tres)")
	check_eq(s.base_range, WorldScale.to_px(520.0), "런타임 사거리는 한 번 환산")
	check_eq(s.sticky_lock_time, 0.14, "스티키 0.14s")
	check_eq(s.tether_break_multiplier, 1.25, "테더 1.25x")
	check_eq(s.ground_recoil_percent, 0.0, "접지 반동 0%")
	var light := field.spawn_platform(&"standard_light", 1500.0, 0.0)
	var medium := field.spawn_platform(&"standard_medium", 1500.0, 0.5)
	check_eq(BeamTargeting.range_for(light, s), WorldScale.to_px(520.0) * 1.35, "경량 사거리 = 520 GDD ×1.35 (px 환산)")
	check_eq(BeamTargeting.range_for(medium, s), WorldScale.to_px(520.0), "중량 사거리 = 520 GDD")
	_clear_platforms()

	# ── 접지: 앵커 위에 서서 경량을 인력 ──
	var anchor := field.spawn_platform(&"anchor", 1400.0, 0.0)
	_settle_on(anchor)
	check(player.is_grounded() and player.grounded_on == anchor, "앵커에 착지")
	var tgt := field.spawn_platform(&"standard_light", 1400.0 + 120.0, 0.05)
	field.step(DT)
	gun.simulate(DT, _in(false, false, tgt.world_position()))
	check(gun.hovered == tgt, "커서 위 경량 발판 락온")
	check(events.has("lock"), "beam_lock_changed 신호")
	# 서 있는 발판은 후보 아님
	gun.simulate(DT, _in(false, false, anchor.world_position()))
	check(gun.hovered != anchor, "서 있는 발판은 락온 안 됨")
	# 스티키 0.14s: 후보가 없어지도록 조준을 멀리(블랙홀 반대편) 옮긴다
	gun.simulate(DT, _in(false, false, tgt.world_position()))
	var far_aim := -player.position
	var held := 0
	for i in 30:
		gun.simulate(DT, _in(false, false, far_aim))
		if gun.hovered == tgt:
			held += 1
	check(held >= 8 and held <= 10, "스티키 유예 ≈0.14s(8~9스텝) 유지: %d스텝" % held)
	check(gun.hovered == null, "유예 뒤 락온 해제")

	# 인력 빔: 반동 0%, 발판이 다가옴, 에너지 접지 저소모
	var pv_before := player.velocity
	var d0 := tgt.world_position().distance_to(player.position)
	var e0 := gun.energy
	for i in 30:
		field.step(DT)
		gun.simulate(DT, _in(false, true, tgt.world_position()))
	check(gun.tether == tgt, "RMB 홀드 → 테더 래치")
	check(events.has("started") and events.started[-1][1] == &"attract" and events.started[-1][2] == true, "beam_started(attract, grounded)")
	check(player.velocity == pv_before, "접지 반동 0%: 플레이어 속도 변화 없음")
	check(gun.last_player_accel == Vector2.ZERO, "접지 플레이어 가속 0")
	var d1 := tgt.world_position().distance_to(player.position)
	check(d1 < d0, "인력으로 발판이 다가옴: %.1f → %.1f px" % [d0, d1])
	check(absf((e0 - gun.energy) - s.energy_drain_ground * 30 * DT) < 0.5, "접지 소모 20/s: %.2f" % (e0 - gun.energy))
	# 궤도 브레이크: 플레이어 바로 바깥(같은 θ) 발판을 인력 → 당김은 반경 방향뿐. 접선 속도 차이 +40을 걸고
	# 같은 r·같은 차이의 자유 발판과 비교한다(플레이어 ω × 대상 r 쪽으로 감쇠).
	gun.simulate(DT, _in())
	var braked := field.spawn_platform(&"standard_medium", anchor.orbit_r + 110.0, anchor.orbit_theta)
	var free := field.spawn_platform(&"standard_medium", anchor.orbit_r + 110.0, anchor.orbit_theta + 2.0)
	braked.vt = 40.0
	free.vt = 40.0
	gun.hovered = null
	for i in 20:
		field.step(DT)
		player.simulate(DT, {"move": 0.0})
		gun.simulate(DT, _in(false, true, braked.world_position()))
	check(gun.tether == braked, "궤도 브레이크 대상 래치")
	var omega_p := OrbitalPhysics.kepler_omega(gun.gravity, anchor.orbit_r)
	var rel_b := absf(braked.get_polar_velocity().y - omega_p * braked.orbit_r)
	var rel_f := absf(free.get_polar_velocity().y - omega_p * free.orbit_r)
	check(rel_b < rel_f * 0.25, "궤도 브레이크: 상대 접선 속도 %.1f(빔) < %.1f(자유)의 1/4" % [rel_b, rel_f])
	var dv := gun._orbit_brake_delta(braked, DT)
	check_eq(dv, (omega_p * braked.orbit_r - braked.get_polar_velocity().y) * minf(1.0, DT * s.orbit_brake_rate), "브레이크 식 = (ωp·r − vt)·min(1, 6.5dt)")
	gun.simulate(DT, _in())
	gun.hovered = null
	gun.simulate(DT, _in(false, false, tgt.world_position()))
	gun.simulate(DT, _in(false, true, tgt.world_position()))
	check(gun.tether == tgt, "원래 대상 다시 래치")
	# 고스트 호
	var ghost := gun.ghost_points()
	check(ghost.size() == GravityGun.GHOST_SAMPLES + 1, "고스트 호 점 수")
	check(ghost[0].distance_to(tgt.world_position()) < 0.01, "고스트 호 시작 = 대상 위치")
	check(ghost[-1].distance_to(ghost[0]) > 0.5, "고스트 호 0.4s 끝점이 움직임")
	# 버튼 해제 → 그 스텝에 힘 종료
	gun.simulate(DT, _in(false, false, tgt.world_position()))
	check(gun.tether == null and events.ended[-1][1] == &"released", "버튼 해제 → 즉시 해제(released)")
	var vr_rel := tgt.vr
	var vt_rel := tgt.vt
	gun.simulate(DT, _in(false, false, tgt.world_position()))
	check(tgt.vr == vr_rel and tgt.vt == vt_rel, "해제 뒤 빔 힘 없음")
	check(gun.last_beam_accel == Vector2.ZERO, "해제 뒤 빔 가속 0")
	# 접지 회복
	gun.energy = 50.0
	gun.simulate(DT * 10, _in())
	check(absf(gun.energy - (50.0 + s.energy_regen_ground * DT * 10)) < 0.01, "접지 회복 60/s")
	# 커서 상태(접지)
	gun.reticle.refresh()
	check(gun.reticle.grounded_style, "접지 커서 = 십자선")

	# 테더 1.25x 래치: 사거리 1.0~1.25 사이는 유지, 넘으면 끊김
	_reset_gun()
	var range_l := BeamTargeting.range_for(tgt, s)
	gun.simulate(DT, _in(true, false, tgt.world_position()))
	check(gun.tether == tgt and gun.mode == GravityGun.Mode.REPEL, "LMB → 척력 래치")
	var base_theta := anchor.orbit_theta
	tgt.orbit_theta = base_theta
	tgt.orbit_r = anchor.orbit_r + range_l * 1.15
	gun.simulate(DT, _in(true, false, tgt.world_position()))
	check(gun.tether == tgt, "사거리 1.15x: 래치 유지")
	tgt.orbit_r = anchor.orbit_r + range_l * 1.3
	gun.simulate(DT, _in(true, false, tgt.world_position()))
	check(gun.tether == null and events.ended[-1][1] == &"out_of_range", "사거리 1.3x: 래치 끊김(out_of_range)")
	_clear_platforms()

	# ── 공중: 질량 편향 반동 ──
	var cases := [[&"standard_light", Vector2(0.85, 0.15)], [&"standard_medium", Vector2(0.5, 0.5)], [&"anchor", Vector2(0.1, 0.9)], [&"shelter", Vector2(0.1, 0.9)]]
	var total := s.air_total_accel
	for c in cases:
		_float_at(1600.0, 0.0)
		check(not player.is_grounded(), "공중 상태")
		var p := field.spawn_platform(c[0], 1600.0 + 150.0, 0.0)
		_reset_gun()
		gun.simulate(DT, _in(false, false, p.world_position())) # 락온
		var u := (p.world_position() - player.position).normalized()
		var v_before := player.velocity
		var vr_before := p.vr
		var vt_before := p.vt
		gun.simulate(DT, _in(true, false, p.world_position())) # 척력 1스텝
		var dv_player := player.velocity - v_before
		var dv_plat := PolarMath.radial_unit(p.world_position()) * (p.vr - vr_before) + PolarMath.tangent_unit(p.world_position()) * (p.vt - vt_before)
		var share: Vector2 = c[1]
		check_eq(p.get_recoil_shares(), share, "%s 비율 (mass_balance.csv)" % c[0])
		check(dv_player.distance_to(-u * total * share.y * DT) < 0.01, "%s 플레이어 반동 = 총 가속×%.2f (척력: 반대쪽)" % [c[0], share.y])
		check(dv_plat.distance_to(u * total * share.x * DT) < 0.01, "%s 발판 = 총 가속×%.2f (바깥으로)" % [c[0], share.x])
		check(events.started[-1][2] == false, "%s beam_started grounded=false" % c[0])
		var e_before := gun.energy
		gun.simulate(DT, _in(true, false, p.world_position()))
		check(absf((e_before - gun.energy) - s.energy_drain_air * DT) < 0.01, "%s 공중 소모 78/s" % c[0])
		_clear_platforms()
	gun.simulate(DT, _in())

	# 인력 공중: 플레이어가 대상 쪽으로
	_float_at(1600.0, 0.0)
	var heavy := field.spawn_platform(&"anchor", 1600.0 + 150.0, 0.0)
	_reset_gun()
	gun.simulate(DT, _in(false, false, heavy.world_position()))
	gun.simulate(DT, _in(false, true, heavy.world_position()))
	var to_t := (heavy.world_position() - player.position).normalized()
	check(player.velocity.dot(to_t) > 0.0, "공중 인력(고중량 윈치): 플레이어가 대상 쪽으로")
	# 공중에서는 회복 없음
	gun.simulate(DT, _in())
	var e_air := gun.energy
	gun.simulate(DT * 10, _in())
	check(gun.energy == e_air, "공중에서는 에너지 회복 없음")
	gun.reticle.refresh()
	check(not gun.reticle.grounded_style, "공중 커서 = 괄호")

	# Catch Brake: 반동 반대 방향(바깥으로 떨어지던) 속도를 처음 0.12s 동안 감쇠
	_reset_gun()
	_float_at(1600.0, 0.0)
	gun.simulate(DT, _in(false, false, heavy.world_position()))
	player.velocity = -to_t * 100.0 # 인력 반동 방향(대상 쪽)의 반대로 움직이는 중
	gun.simulate(DT, _in(false, true, heavy.world_position()))
	var against := player.velocity.dot(to_t)
	var no_brake := -100.0 + total * 0.9 * DT
	check(against > no_brake + 20.0, "Catch Brake: 반대 속도 감쇠 (%.1f > 감쇠 없을 때 %.1f)" % [against, no_brake])
	for i in 12:
		gun.simulate(DT, _in(false, true, heavy.world_position()))
	check(gun.air_hold_elapsed > s.catch_brake_time, "0.12s 지난 뒤 Catch Brake 끝")

	# 과열: 에너지 0 → 해제(overheat), 재래치 불가 → 접지 회복 25 이상에서 해제
	gun.energy = 0.5
	gun.simulate(DT, _in(false, true, heavy.world_position()))
	check(gun.overheated and gun.tether == null and events.ended[-1][1] == &"overheat", "에너지 소진 → 과열 해제")
	gun.simulate(DT, _in(false, true, heavy.world_position()))
	check(gun.tether == null, "과열 중 재래치 안 됨")
	_clear_platforms()
	var ground := field.spawn_platform(&"anchor", 1400.0, 0.0)
	_settle_on(ground)
	check_eq(gun.energy, s.energy_max, "착지 신호가 다음 빔 틱 전에 즉시 완충")
	check(not gun.overheated and not events.energy[-1][2], "착지 즉시 과열 해제와 에너지 신호")
	gun.energy = 0.0
	gun.overheated = true
	gun.simulate(0.2, _in())
	check(gun.overheated, "회복 12 < 25: 과열 유지")
	gun.simulate(0.3, _in())
	check(not gun.overheated and gun.energy >= s.overheat_recovery, "착지 회복 25 이상 → 과열 해제 (%.1f)" % gun.energy)
	check(events.has("energy") and events.energy[-1][1] == s.energy_max, "beam_energy_changed(energy, max, overheated)")

	# 대상 소실
	var lost := field.spawn_platform(&"standard_light", ground.orbit_r + 100.0, 0.02)
	gun.simulate(DT, _in(false, false, lost.world_position()))
	gun.simulate(DT, _in(true, false, lost.world_position()))
	check(gun.tether == lost, "래치")
	lost.removed = true
	gun.simulate(DT, _in(true, false, lost.world_position()))
	check(gun.tether == null and events.ended[-1][1] == &"target_lost", "대상 제거 → target_lost")

	for move in [-1.0, 1.0]:
		_clear_platforms()
		_reset_gun()
		var ledge := field.spawn_platform(&"anchor", 1400.0, 0.0)
		_settle_on(ledge)
		var target := field.spawn_platform(&"standard_medium", ledge.orbit_r + 120.0, ledge.orbit_theta)
		gun.simulate(DT, _in(false, true, target.world_position()))
		check(gun.tether == target and gun.tether_grounded, "가장자리 이탈 전 접지 인력 유지")
		field.step(DT)
		player.local_offset = move * (ledge.surface_width * 0.5 + player.body_width * PhysicsDefaults.WALK_OFF_SLACK)
		player.simulate(DT, {"move": move})
		check(player.is_grounded() and player.grounded_platform() == null, "A/D 이탈 후 코요테 점프 유예 유지")
		gun.reticle.refresh()
		check(not gun.reticle.grounded_style, "발판 이탈 직후 공중 커서")
		var energy_before := gun.energy
		gun.simulate(DT, _in(false, true, target.world_position()))
		check(gun.tether == target and not gun.tether_grounded and gun.last_player_accel.length() > 0.0, "홀드 중 공중 래치·반동")
		check(absf(energy_before - gun.energy - s.energy_drain_air * DT) < 0.001 and not target.ground_beam_pending,
			"이탈 뒤 공중 소모율 적용 및 접지 인력 요청 없음")
		player.simulate(DT, {"jump_pressed": true, "jump_released": true})
		check(player.coyote_timer == 0.0 and player.velocity.dot(PolarMath.radial_unit(player.position)) > 0.0, "유예 안 Space 점프 성공")
		_settle_on(ledge)
		check(player.grounded_platform() == ledge and gun.energy == s.energy_max, "재착지에서 즉시 완충")

	for sig in links:
		sig.disconnect(links[sig])
	_clear_platforms()
	gun.queue_free()
	player.queue_free()
	field.free()
	await tree.process_frame
