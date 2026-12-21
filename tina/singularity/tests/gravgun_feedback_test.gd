extends "res://tests/support/test_case.gd"

## 중력총 피드백(GDD §9-4, §9-6): 커서 원형 게이지 상태(비율 = 에너지, 색, 경고, 착지 회복 표시)와
## 밀기·당기기 합성 효과음(시작·정지 상태 전환, 피치·컷오프 방향, 공중 저잔량 LFO).

const DT := 1.0 / 60.0
const Spec := preload("res://scripts/gravgun/gravgun_gauge_spec.gd")

var player: PlayerBody
var field: PlatformField
var gun: GravityGun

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
	_gauge_ratio()
	_gauge_ring()
	_gauge_palette()
	_gauge_refill()
	_audio()
	gun.queue_free()
	player.queue_free()

func _float() -> void:
	player.place_at_polar(2000.0, 0.0)
	player.velocity = Vector2.ZERO

func _gauge_ratio() -> void:
	var cap := gun.settings.energy_max
	for e in [cap, cap * 0.73, cap * 0.5, cap * 0.249, 0.0]:
		gun.energy = e
		check(absf(gun.gauge_state().ratio - e / cap) < 1e-6, "게이지 비율 = 에너지/최대 (%.1f)" % e)
	gun.energy = cap

func _ring_pixels() -> Array[Vector2i]:
	var out: Array[Vector2i] = []
	var r := Spec.INNER_RADIUS + Spec.THICKNESS
	for y in range(-r, r + 1):
		for x in range(-r, r + 1):
			if Spec.in_ring(Vector2i(x, y)):
				out.append(Vector2i(x, y))
	return out

func _gauge_ring() -> void:
	var ring := _ring_pixels()
	check(ring.size() > 100, "링 픽셀 수 %d (반경 %d, 두께 %d)" % [ring.size(), Spec.INNER_RADIUS, Spec.THICKNESS])
	for ratio in [0.0, 0.1, 0.25, 0.5, 0.9, 1.0]:
		var lit := 0
		for p in ring:
			if Spec.is_lit(p, ratio):
				lit += 1
		var share := float(lit) / ring.size()
		check(absf(share - ratio) < 0.04, "켜진 픽셀 비율 %.3f ≈ 에너지 비율 %.2f" % [share, ratio])
	check(Spec.is_lit(Vector2i(0, -Spec.INNER_RADIUS), 0.01) and not Spec.is_lit(Vector2i(-1, -Spec.INNER_RADIUS), 0.01),
		"12시에서 시계 방향으로 채움")
	check(Spec.is_lit(Vector2i(Spec.INNER_RADIUS, 0), 0.26) and not Spec.is_lit(Vector2i(0, Spec.INNER_RADIUS), 0.49),
		"3시 = 25%, 6시 = 50%")

func _gauge_palette() -> void:
	_float()
	gun.overheated = false
	gun.energy = gun.settings.energy_max
	check(not gun.is_player_grounded(), "공중 배치")
	check_eq(gun.gauge_state().palette, Spec.Palette.AIR_IDLE, "대상 없는 공중에서도 발사 가능 색")
	check_eq(gun.gauge_state().color, Color("#38bdf8"), "공중 대기 파랑")
	gun.energy = gun.settings.energy_max * 0.2
	check_eq(gun.gauge_state().palette, Spec.Palette.AIR_IDLE, "20% 잔량으로 발사 가능하면 파랑")
	gun.energy = gun.settings.energy_min_to_fire
	check_eq(gun.gauge_state().palette, Spec.Palette.UNAVAILABLE, "재발사 최소치에서는 발사 불가")
	gun.energy = 0.0
	check_eq(gun.gauge_state().palette, Spec.Palette.UNAVAILABLE, "완전 고갈")
	gun.energy = gun.settings.energy_max
	gun.overheated = true
	check_eq(gun.gauge_state().palette, Spec.Palette.UNAVAILABLE, "과열 우선")
	gun.overheated = false
	check_eq(Spec.color_for(Spec.Palette.GROUND_IDLE), Spec.GROUND, "접지 시안")
	check_eq(Spec.color_for(Spec.Palette.AIR_BEAM), Color("#60a5fa"), "공중 빔 파랑")

func _gauge_refill() -> void:
	_float()
	gun.energy = 12.0
	gun.refill_flash = 0.0
	gun._on_player_landed(null, &"medium", 0.0) # 공중 배치라 grounded_platform() == null → 같은 지지
	var st := gun.gauge_state()
	check_eq(st.ratio, 1.0, "착지 즉시 비율 1.0(표시 보간 없음)")
	check(st.flash > 0.99 and st.flash_hold, "착지 회복 섬광 시작")
	gun._process(Spec.FLASH_HOLD + 0.01)
	st = gun.gauge_state()
	check(not st.flash_hold and st.flash > 0.0, "섬광 뒤 바깥 고리 페이드")
	gun._process(Spec.REFILL_SECONDS)
	check_eq(gun.gauge_state().flash, 0.0, "회복 표시 종료")
	gun._on_player_landed(null, &"medium", 0.0)
	check_eq(gun.refill_flash, 0.0, "이미 가득이면 섬광 없음")

func _audio() -> void:
	var a: GravgunAudio = gun.audio
	check(a != null and a.get_parent() == gun, "GravityGun 아래 효과음 노드")
	check(a.stream is AudioStreamGenerator, "AudioStreamGenerator 단일 루프")
	var expected_bus := GravgunAudio.BUS if AudioServer.get_bus_index(GravgunAudio.BUS) >= 0 else &"Master"
	check_eq(a.bus, expected_bus, "버스 Gravgun(없으면 Master)")
	check(GravgunAudio.PUSH_PITCH >= 1.15 and GravgunAudio.PUSH_PITCH <= 1.25, "밀기 피치 1.15~1.25x")
	check(GravgunAudio.PULL_PITCH >= 0.80 and GravgunAudio.PULL_PITCH <= 0.90, "당기기 피치 0.80~0.90x")
	check(GravgunAudio.PUSH_CUTOFF > GravgunAudio.BASE_CUTOFF and GravgunAudio.PULL_CUTOFF < GravgunAudio.BASE_CUTOFF, "컷오프 밀기 상향·당기기 하향")
	check_eq(a.state, GravgunAudio.State.IDLE, "처음은 정지")

	# 밀기 시작 → 유지 → 해제 → 정지
	check_eq(a.update_voice(GravgunAudio.Voice.PUSH, false, 1.0, DT), GravgunAudio.State.PLAYING, "밀기 시작")
	check(a.playing, "밀기 재생 중")
	check(absf(a.pitch_scale_now - GravgunAudio.PUSH_PITCH) < 1e-4, "시작 피치 = 밀기 피치(미끄러짐 없음)")
	for i in 6:
		a.update_voice(GravgunAudio.Voice.PUSH, false, 1.0, DT)
	check_eq(a.envelope, 1.0, "어택 끝")
	var loud := _rms(a.render(2048))
	check(loud > 0.01, "밀기 음 출력 RMS %.4f" % loud)
	check(not a.warn, "접지는 경고 없음")
	check_eq(a.update_voice(GravgunAudio.Voice.NONE, false, 1.0, DT), GravgunAudio.State.RELEASING, "버튼 해제 → 감쇠")
	var steps := 0
	while a.state != GravgunAudio.State.IDLE and steps < 60:
		a.update_voice(GravgunAudio.Voice.NONE, false, 1.0, DT)
		steps += 1
	check_eq(a.state, GravgunAudio.State.IDLE, "감쇠 후 정지 (%d 프레임)" % steps)
	check(steps * DT <= GravgunAudio.RELEASE_SECONDS + 2 * DT, "감쇠 %.2fs 이내" % GravgunAudio.RELEASE_SECONDS)
	check(not a.playing, "정지 시 재생 중단")
	check(_rms(a.render(512)) == 0.0, "정지 상태 무음")

	# 당기기: 피치·컷오프 하향
	a.update_voice(GravgunAudio.Voice.PULL, false, 1.0, DT)
	check(absf(a.pitch_scale_now - GravgunAudio.PULL_PITCH) < 1e-4, "당기기 피치")
	check(a.cutoff_now < GravgunAudio.BASE_CUTOFF, "당기기 컷오프 하향")
	# 감쇠 중 다른 모드로 다시 잡으면 같은 목소리가 미끄러져 이어진다
	a.update_voice(GravgunAudio.Voice.NONE, false, 1.0, DT)
	check_eq(a.update_voice(GravgunAudio.Voice.PUSH, false, 1.0, DT), GravgunAudio.State.PLAYING, "감쇠 중 재시작")
	check(a.pitch_scale_now > GravgunAudio.PULL_PITCH and a.pitch_scale_now < GravgunAudio.PUSH_PITCH, "모드 전환 글라이드")

	# 공중 저잔량 LFO
	a.update_voice(GravgunAudio.Voice.PUSH, true, 0.5, DT)
	check(not a.warn, "공중 50%는 경고 없음")
	a.update_voice(GravgunAudio.Voice.PUSH, false, 0.1, DT)
	check(not a.warn, "접지 10%는 경고 없음")
	a.update_voice(GravgunAudio.Voice.PUSH, true, 0.2, DT)
	check(a.warn, "공중 25% 미만 경고 LFO")
	for i in 30:
		a.update_voice(GravgunAudio.Voice.PUSH, true, 0.2, DT)
	var env := _block_rms(a.render(int(GravgunAudio.MIX_RATE / 2.0)), 256)
	check(env.max() > env.min() * 1.6, "LFO 트레몰로로 진폭이 흔들림 (%.4f~%.4f)" % [env.min(), env.max()])
	check(a.cutoff_now < GravgunAudio.PUSH_CUTOFF, "공중 저잔량은 컷오프가 어두워짐")
	a.update_voice(GravgunAudio.Voice.NONE, true, 0.2, 1.0)
	check_eq(a.state, GravgunAudio.State.IDLE, "끝: 정지")

	# GravityGun 상태와 연결
	a.gun = gun
	gun.tether = null
	gun.mode = GravityGun.Mode.NONE
	a.update_from_gun()
	check_eq(a.state, GravgunAudio.State.IDLE, "빔 없음 → 무음")
	var target := OrbitPlatform.new() # 연결 검사용(is_beaming = tether 존재)
	gun.tether = target
	gun.mode = GravityGun.Mode.ATTRACT
	a.update_from_gun()
	check(a.state == GravgunAudio.State.PLAYING and a.voice == GravgunAudio.Voice.PULL, "인력 빔 → 당기기 음")
	gun.mode = GravityGun.Mode.REPEL
	a.update_from_gun()
	check_eq(a.voice, GravgunAudio.Voice.PUSH, "척력 빔 → 밀기 음")
	gun.tether = null
	gun.mode = GravityGun.Mode.NONE
	a.update_from_gun()
	check_eq(a.state, GravgunAudio.State.RELEASING, "빔 끝 → 감쇠")
	a.gun = null
	target.free()

func _rms(buf: PackedVector2Array) -> float:
	if buf.is_empty():
		return 0.0
	var sum := 0.0
	for v in buf:
		sum += v.x * v.x
	return sqrt(sum / buf.size())

func _block_rms(buf: PackedVector2Array, block: int) -> Array:
	var out := []
	for start in range(0, buf.size() - block, block):
		out.append(_rms(buf.slice(start, start + block)))
	return out
