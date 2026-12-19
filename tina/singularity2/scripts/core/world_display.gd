class_name WorldDisplay
extends CanvasLayer

## 월드 표시 계층(scenes/main.tscn의 `World`, CanvasLayer 0). 담당: hl-godot-architect.
## 규칙(hl-spaghetti-shader 계약, scripts/render/README.md "줌과 GPU 확인"):
##   - 월드 버퍼(%WorldViewport) 크기는 자동 stretch가 아니라 여기서 직접 정한다: 정수 배율 사다리(DEV_RULES §2).
##     단계 = 정수 출력 배율 k, 버퍼 = 물리 출력 / k. 최대 논리 높이를 넘으면 가운데 정렬한다.
##     요청 크기 = ZoomSteps.requested_step(camera_config, r, 0, physical_output_size()).
##     r은 bootstrap이 넘기는 유효 반경(카메라 effective_zoom_radius = 고도 + 속도 앞당김, GDD 단위).
##     버퍼 단계의 권위는 여기다(카메라 requested_buffer_size()는 같은 계산의 참고값).
##     창 크기가 바뀌면(size_changed → relayout) 새 사다리로 다시 계산한다(가장 가까운 단계로 즉시 맞춤).
##   - Camera2D zoom은 항상 (1,1). 1 월드 단위 = 버퍼 1 논리 px.
##   - 버퍼는 물리 출력 픽셀에 정수 배율(Nearest)로만 표시한다. 출력이 작으면 비정수로 줄이지 않고 보이는 영역을 자른다
##     (pixel_world_view.gd layout()). 남는 가장자리는 기본 배경색 여백.
##   - 이 CanvasLayer의 transform은 루트 창의 canvas_items 배율(stretch)을 되돌려, 자식 좌표를 물리 픽셀로 만든다.
##     HUD(CanvasLayer 1)는 원래 배율(480×270 논리 → 정수배)을 그대로 쓰며 월드 버퍼 크기와 무관하다.
## 좌표 4종(DEV_RULES §2):
##   물리 화면 px(루트 렌더 타깃 픽셀) ─(display_rect 원점, ÷output_scale)→ 버퍼 논리 px ─(카메라 canvas transform 역)→ 월드 단위
##   루트 뷰포트 좌표(HUD 논리 px, InputEvent.position) ─(루트 final transform)→ 물리 화면 px
## 마우스는 SubViewportContainer가 같은 역변환으로 %WorldViewport에 넘기므로, 월드 노드는 get_global_mouse_position()을
## 그대로 쓸 수 있다. 루트 쪽 입력을 월드로 바꿀 때는 event_to_world()/screen_to_world()를 쓴다.

## 표시가 바뀜. world_size = 버퍼(=보이는 월드 영역) 크기, output_scale = 정수 배율, rect = 물리 px 표시 사각형
signal world_view_changed(world_size: Vector2i, output_scale: int, rect: Rect2i)

const DEFAULT_SIZE := ZoomSteps.BASE_BUFFER ## 카메라 설정이 없을 때만 쓰는 요청 크기

@onready var view: SubViewportContainer = %WorldView
@onready var viewport: SubViewport = %WorldViewport

var steps := ZoomSteps.new() ## 사다리 단계 + 히스테리시스 상태
var camera_config: CameraConfig ## 사다리 필드는 GDD 고도·논리 px 단위(GameData 원본 그대로)
var radius := -1.0 ## 유효 반경(GDD). 아직 받지 못했으면 음수 → 기준 단계(비율 1)
var requested := DEFAULT_SIZE
var world_size := DEFAULT_SIZE
var output_scale := 1
var display_rect := Rect2i()
var _dive_zoom_step := 0
## 0이 아니면 창 크기 대신 이 물리 출력 크기로 배치한다(테스트·캡처용).
var output_override := Vector2i.ZERO

func _ready() -> void:
	if camera_config == null and GameData.data != null:
		camera_config = GameData.data.camera
	view.stretch = false
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	get_viewport().size_changed.connect(relayout)
	relayout()

# ── 명령 (연결은 bootstrap) ─────────────────────────────────────────────
func on_altitude_changed(r: float, _theta: float) -> void:
	radius = r
	_update_requested()

func set_output_override(size: Vector2i) -> void:
	output_override = size
	relayout()

func _update_requested() -> void:
	relayout()

func set_dive_zoom_step(step: int) -> void:
	if step != _dive_zoom_step:
		_dive_zoom_step = step
		relayout()

## 이 물리 출력에서의 요청 버퍼(사다리 단계). 고도를 아직 모르면 기준 비율 1이 되는 반경(zoom_contraction_r_far)을 쓴다.
func _requested_for(output: Vector2i) -> Vector2i:
	if camera_config == null:
		return DEFAULT_SIZE
	var r := radius if radius >= 0.0 else camera_config.zoom_contraction_r_far
	var normal := steps.requested_step(camera_config, r, 0.0, output)
	if _dive_zoom_step == 0:
		return normal
	var scale_factor: int = ZoomSteps.layout(normal, output).scale
	scale_factor += _dive_zoom_step * maxi(1, roundi(scale_factor / 4.0))
	return Vector2i(maxi(1, output.x / scale_factor), maxi(1, output.y / scale_factor))

## 이 창의 사다리(버퍼 크기, 높이 오름차순). 테스트·디버그용
func ladder() -> Array[Vector2i]:
	if camera_config == null:
		return [DEFAULT_SIZE]
	return ZoomSteps.ladder(camera_config, physical_output_size())

## 물리 출력 크기 = 루트 렌더 타깃 픽셀. canvas_items + integer 배율에서는 창 크기가 아니라
## (루트 논리 크기 × 정수 배율)이다(예: 1920×1055 창 → 491×270 × 3 = 1473×810, 남는 창 픽셀은 엔진이 여백 처리).
## 루트 final transform이 이 타깃 기준이므로 월드도 같은 기준을 써야 HUD·입력 좌표와 어긋나지 않는다.
func physical_output_size() -> Vector2i:
	if output_override != Vector2i.ZERO:
		return output_override
	if DisplayServer.get_name() == "headless": # 헤드리스 창은 64×64로 보고된다 → 설정된 창 크기를 쓴다
		return Vector2i(
			int(ProjectSettings.get_setting("display/window/size/window_width_override", 1920)),
			int(ProjectSettings.get_setting("display/window/size/window_height_override", 1080)))
	return Vector2i((get_viewport().get_visible_rect().size * _stretch_scale()).round())

## 루트 canvas_items 정수 배율(HUD 논리 px → 렌더 타깃 px)
func _stretch_scale() -> Vector2:
	return get_viewport().get_final_transform().get_scale()

func relayout() -> void:
	if not is_node_ready():
		return
	# 루트 canvas_items 배율만 되돌린다 → 이 레이어 안의 1 단위 = 루트 렌더 타깃 1 px.
	# final transform의 이동 성분(창 가운데 정렬 여백)은 엔진이 창에 붙일 때 적용하므로 여기서 되돌리지 않는다.
	transform = Transform2D(0.0, Vector2.ONE / _stretch_scale(), 0.0, Vector2.ZERO)
	var output := physical_output_size()
	requested = _requested_for(output)
	var layout := ZoomSteps.layout(requested, output)
	var changed: bool = layout.world_size != world_size or layout.scale != output_scale or layout.rect != display_rect
	if not changed and viewport.size == world_size:
		return # 매 물리 스텝 altitude_changed → 바뀐 게 없으면 노드를 건드리지 않는다
	world_size = layout.world_size
	output_scale = layout.scale
	display_rect = layout.rect
	viewport.size = world_size
	view.scale = Vector2.ONE * output_scale
	view.position = Vector2(display_rect.position)
	view.size = Vector2(world_size)
	if changed:
		world_view_changed.emit(world_size, output_scale, display_rect)

# ── 좌표 변환 ───────────────────────────────────────────────────────────
## 물리 화면 px → 버퍼 논리 px (표시 사각형 원점과 정수 배율의 역변환)
func screen_to_buffer(screen_px: Vector2) -> Vector2:
	return (screen_px - Vector2(display_rect.position)) / float(output_scale)

func buffer_to_screen(buffer_px: Vector2) -> Vector2:
	return buffer_px * float(output_scale) + Vector2(display_rect.position)

## 물리 화면 px → 월드 단위 (카메라 회전·위치 포함)
func screen_to_world(screen_px: Vector2) -> Vector2:
	return viewport.get_canvas_transform().affine_inverse() * screen_to_buffer(screen_px)

func world_to_screen(world_pos: Vector2) -> Vector2:
	return buffer_to_screen(viewport.get_canvas_transform() * world_pos)

## 루트 뷰포트 좌표(HUD 논리 px, 루트가 받은 InputEvent.position) → 물리 화면 px(렌더 타깃 기준).
## OS 창 픽셀 = 이 값 + 창 가운데 정렬 여백(get_final_transform().origin).
func root_to_screen(root_pos: Vector2) -> Vector2:
	return root_pos * _stretch_scale()

## 루트가 받은 마우스 이벤트 → 월드 단위
func event_to_world(event: InputEventMouse) -> Vector2:
	return screen_to_world(root_to_screen(event.position))

## 월드 단위 → 루트 뷰포트 좌표(HUD 논리 px). 튜토리얼 안내처럼 HUD에서 월드 대상을 가리킬 때 쓴다.
func world_to_root(world_pos: Vector2) -> Vector2:
	return world_to_screen(world_pos) / _stretch_scale()

## 물리 화면 점이 월드 표시 사각형 안인지(여백 클릭 무시용)
func has_screen_point(screen_px: Vector2) -> bool:
	return Rect2(display_rect).has_point(screen_px)
