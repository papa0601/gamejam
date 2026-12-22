class_name FixedWorldDisplay
extends WorldDisplay

## [singularity2 연결 코드] 1A: papa 카메라가 줌을 맡으므로 tina 월드 버퍼는 사다리 대신 고정 960×540.
## 정수 배율 확대·가운데 정렬·입력 역변환은 WorldDisplay를 그대로 쓴다.
##
## [singularity3] 웹(fill)은 브라우저 창 크기가 제각각이라 정수 배율만 쓰면 화면이 크게 남는다.
## 출력에 꽉 차는 배율로 키우고, 정수가 아니면 world_fill 셰이더로 픽셀 굵기를 고르게 한다.
const FIXED_BUFFER := Vector2i(960, 540)
const FILL_SHADER := preload("res://shaders/world_fill.gdshader")

var fill := OS.has_feature("web")
var fill_scale := 1.0
var _fill_material := ShaderMaterial.new()


func _requested_for(_output: Vector2i) -> Vector2i:
	return FIXED_BUFFER


func relayout() -> void:
	if not fill:
		super.relayout()
		return
	if not is_node_ready():
		return
	transform = Transform2D(0.0, Vector2.ONE / _stretch_scale(), 0.0, Vector2.ZERO)
	var output := Vector2(physical_output_size())
	var buffer := Vector2(FIXED_BUFFER) # 창이 버퍼보다 작아도 자르지 않고 줄인다
	fill_scale = minf(output.x / buffer.x, output.y / buffer.y)
	var whole := roundf(fill_scale)
	var exact := whole >= 1.0 and absf(fill_scale - whole) * buffer.x < 1.0 # 1px도 안 남으면 정수 배율로 본다
	if exact:
		fill_scale = whole
	_fill_material.shader = FILL_SHADER
	view.material = null if exact else _fill_material
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if exact else CanvasItem.TEXTURE_FILTER_LINEAR
	view.scale = Vector2.ONE * fill_scale
	view.position = ((output - buffer * fill_scale) * 0.5).round()
	view.size = buffer
	viewport.size = FIXED_BUFFER
	requested = FIXED_BUFFER
	world_size = FIXED_BUFFER
	output_scale = maxi(1, int(fill_scale))
	display_rect = Rect2i(Vector2i(view.position), Vector2i((buffer * fill_scale).round()))
	world_view_changed.emit(world_size, output_scale, display_rect)


func screen_to_buffer(screen_px: Vector2) -> Vector2:
	return (screen_px - view.position) / fill_scale if fill else super.screen_to_buffer(screen_px)


func buffer_to_screen(buffer_px: Vector2) -> Vector2:
	return buffer_px * fill_scale + view.position if fill else super.buffer_to_screen(buffer_px)


func has_screen_point(screen_px: Vector2) -> bool:
	return Rect2(view.position, Vector2(world_size) * fill_scale).has_point(screen_px) if fill else super.has_screen_point(screen_px)
