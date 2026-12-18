extends CanvasLayer

## 커서 원형 에너지 게이지(GDD §9-4). 크기 = HUD 논리 px(GravgunGaugeSpec), 그림 = shaders/gravgun_gauge.gdshader.
## WorldDisplay가 있으면 루트 뷰포트(HUD 좌표)에 그려 줌 등급과 무관하게 같은 크기로 보인다.
## 없으면(단위 테스트) 부모 뷰포트의 버퍼 px에 그린다. 붙이는 곳은 attach()가 정한다.

const SHADER := preload("res://shaders/gravgun_gauge.gdshader")
const RADIUS := GravgunGaugeSpec.INNER_RADIUS + GravgunGaugeSpec.THICKNESS + GravgunGaugeSpec.OUTLINE_PX + 2
const SIZE := RADIUS * 2 + 1

var gun: Node
var rect := ColorRect.new()
var gauge_material := ShaderMaterial.new()

func _ready() -> void:
	layer = 3
	gauge_material.shader = SHADER
	gauge_material.set_shader_parameter("gauge_size", float(SIZE))
	gauge_material.set_shader_parameter("u_inner_radius", float(GravgunGaugeSpec.INNER_RADIUS))
	gauge_material.set_shader_parameter("u_thickness", float(GravgunGaugeSpec.THICKNESS))
	gauge_material.set_shader_parameter("u_track", GravgunGaugeSpec.TRACK)
	gauge_material.set_shader_parameter("u_outline", GravgunGaugeSpec.OUTLINE)
	gauge_material.set_shader_parameter("u_overheat_color", GravgunGaugeSpec.OVERHEAT)
	gauge_material.set_shader_parameter("u_flash_color", GravgunGaugeSpec.FLASH)
	rect.name = "GaugeRect"
	rect.material = gauge_material
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	rect.size = Vector2(SIZE, SIZE)
	add_child(rect)

func _process(_delta: float) -> void:
	sync()

func sync() -> void:
	if not is_instance_valid(gun) or not gun.has_method(&"gauge_state") or gun.settings == null:
		visible = false
		return
	visible = gun.show_reticle
	var display: Node = gun.get(&"_world_display")
	if is_instance_valid(display) and display.is_inside_tree():
		rect.position = display.world_to_root(gun.aim_world).floor() - Vector2(RADIUS, RADIUS)
	else:
		rect.position = gun.world_to_buffer(gun.aim_world).round() - Vector2(RADIUS, RADIUS)
	var state: Dictionary = gun.gauge_state()
	var palette: int = state.palette
	gauge_material.set_shader_parameter("u_ratio", state.ratio)
	gauge_material.set_shader_parameter("u_color", state.color)
	gauge_material.set_shader_parameter("u_warn", palette == GravgunGaugeSpec.Palette.WARN)
	gauge_material.set_shader_parameter("u_warn_on", state.warn_on)
	gauge_material.set_shader_parameter("u_overheat", palette == GravgunGaugeSpec.Palette.OVERHEAT)
	gauge_material.set_shader_parameter("u_flash", state.flash)
	gauge_material.set_shader_parameter("u_flash_hold", state.flash_hold)

## 레티클이 부른다. WorldDisplay가 있으면 루트 뷰포트에, 없으면 레티클 아래에 붙인다.
static func attach(reticle: Node, gun_node: Node) -> CanvasLayer:
	var gauge: CanvasLayer = (load("res://scripts/render/gravgun_gauge.gd") as GDScript).new()
	gauge.name = "GravgunEnergyGauge"
	gauge.gun = gun_node
	var display: Node = gun_node.get(&"_world_display") if is_instance_valid(gun_node) else null
	if is_instance_valid(display) and reticle.is_inside_tree():
		reticle.get_tree().root.add_child.call_deferred(gauge)
		reticle.tree_exiting.connect(gauge.queue_free)
	else:
		reticle.add_child(gauge)
	return gauge
