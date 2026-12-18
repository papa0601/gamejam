extends AnimatedSprite2D

enum Phase { IDLE, IGNITION, FIRE, EXTINGUISH }
var phase := Phase.IDLE
var travelling := false
var selection: SkinSelectionState
var hull: Sprite2D
var definition: EngineEffectDefinition
var light_nodes: Array[PointLight2D] = []

func _ready() -> void:
	animation_finished.connect(_on_animation_finished)
	frame_changed.connect(_update_lights)
	_hide_effect()

## 항해 상태와 외형은 조립자로부터 전달받습니다.
func setup(skins: SkinSelectionState, visual: Sprite2D, is_travelling: bool) -> void:
	selection = skins
	hull = visual
	travelling = is_travelling
	apply_skin()

## 선체가 같으면 모듈 스킨 변경 때문에 점화를 다시 시작하지 않습니다.
func apply_skin() -> void:
	var skin := selection.catalog.get_ship(selection.ship)
	var next := skin.engine_effect
	var same := definition == next
	if next != null:
		transform = hull.transform
		position = hull.to_global(Vector2(next.mount - skin.origin))
		position = get_parent().to_local(position).snapped(Vector2(4, 4))
	if same:
		return
	definition = next
	for lamp in light_nodes:
		remove_child(lamp)
		lamp.queue_free()
	light_nodes.clear()
	if definition == null:
		_hide_effect()
		sprite_frames = null
		return
	sprite_frames = definition.frames
	for lighting in definition.lights:
		var lamp := PointLight2D.new()
		# UI와 맵은 CanvasLayer 1에 있으므로 월드 레이어만 비춥니다.
		lamp.range_layer_min = 0
		lamp.range_layer_max = 0
		lamp.texture = lighting.texture
		lamp.color = lighting.color
		lamp.texture_scale = lighting.texture_scale / 4.0
		lamp.height = lighting.height
		add_child(lamp)
		light_nodes.append(lamp)
	if travelling:
		_play_phase(Phase.FIRE)
	elif phase == Phase.EXTINGUISH:
		_play_phase(Phase.EXTINGUISH)
	else:
		_hide_effect()

## 정지 중에는 소화를 한 번 재생한 후 이미지와 광원을 모두 끕니다.
func on_travel_state_changed(value: bool) -> void:
	if travelling == value:
		return
	travelling = value
	if definition == null:
		_hide_effect()
	elif travelling:
		_play_phase(Phase.IGNITION)
	elif phase != Phase.IDLE:
		_play_phase(Phase.EXTINGUISH)

func _play_phase(next: Phase) -> void:
	phase = next
	show()
	stop()
	play({Phase.IGNITION: &"ignition", Phase.FIRE: &"fire", Phase.EXTINGUISH: &"extinguish"}[phase])
	_update_lights()

func _on_animation_finished() -> void:
	if phase == Phase.IGNITION and travelling:
		_play_phase(Phase.FIRE)
	elif phase == Phase.EXTINGUISH and not travelling:
		_hide_effect()

func _hide_effect() -> void:
	phase = Phase.IDLE
	stop()
	hide()
	for lamp in light_nodes:
		lamp.enabled = false

func _update_lights() -> void:
	if definition == null or sprite_frames == null:
		return
	var count := sprite_frames.get_frame_count(animation)
	var intensity := 1.0
	if phase == Phase.IGNITION:
		intensity = float(frame + 1) / maxf(1.0, count)
	elif phase == Phase.EXTINGUISH:
		intensity = 1.0 - float(frame + 1) / maxf(1.0, count)
	var size := sprite_frames.get_frame_texture(animation, frame).get_size()
	for i in light_nodes.size():
		var lighting := definition.lights[i]
		var lamp := light_nodes[i]
		lamp.position = Vector2(lighting.center) - size * 0.5
		lamp.global_position = lamp.global_position.snapped(Vector2(4, 4))
		lamp.energy = lighting.energy * intensity
		lamp.enabled = phase != Phase.IDLE and intensity > 0.0
