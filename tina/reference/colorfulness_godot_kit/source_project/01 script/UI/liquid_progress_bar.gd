@tool
extends ProgressBar

@export_group("액체 UI 미리보기")
@export_range(0.0, 1.0, 0.01) var editor_preview_ratio := 0.5:
	set(next):
		editor_preview_ratio = next
		if Engine.is_editor_hint():
			_sync_range()
var liquid_material: ShaderMaterial

func _ready() -> void:
	liquid_material = material as ShaderMaterial
	if liquid_material == null:
		push_warning("액체 게이지의 Material에 ShaderMaterial을 지정하세요.")
		return
	if not Engine.is_editor_hint():
		# 실행 중 진행률이 편집용 Resource나 다른 게이지에 기록되지 않게 분리합니다.
		liquid_material = liquid_material.duplicate() as ShaderMaterial
		material = liquid_material
	_watch_material()
	value_changed.connect(_sync_fill)
	changed.connect(_sync_range)
	resized.connect(_sync_size)
	_sync_size()
	_sync_range()

func _sync_size() -> void:
	if liquid_material != null:
		liquid_material.set_shader_parameter("control_size", size)

func _sync_range() -> void:
	_sync_fill(value)

func _sync_fill(_value: float) -> void:
	if liquid_material != null:
		var progress := editor_preview_ratio if Engine.is_editor_hint() else ratio
		liquid_material.set_shader_parameter("fill_per", progress)

func _sync_editor_preview() -> void:
	if material != liquid_material:
		if liquid_material != null and liquid_material.changed.is_connected(_on_material_changed):
			liquid_material.changed.disconnect(_on_material_changed)
		liquid_material = material as ShaderMaterial
		_watch_material()
		_sync_size()
		_sync_range()

func _watch_material() -> void:
	if liquid_material != null and not liquid_material.changed.is_connected(_on_material_changed):
		liquid_material.changed.connect(_on_material_changed)
	queue_redraw()

func _on_material_changed() -> void:
	queue_redraw()
