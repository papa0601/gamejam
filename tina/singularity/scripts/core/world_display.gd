class_name WorldDisplay
extends CanvasLayer

## 월드 표시 계층(scenes/main.tscn의 `World`, CanvasLayer 0). 담당: hl-godot-architect.
## 규칙(hl-spaghetti-shader 계약, scripts/render/README.md "줌과 GPU 확인"):
##   - 월드 버퍼(%WorldViewport) 크기는 자동 stretch가 아니라 여기서 직접 정한다: 240×135 / 480×270 / 960×540.
##     요청 크기는 pixel_world_view.gd의 requested_size(r, tactical)(고도 히스테리시스 + Z 한 단계 넓게).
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

const ViewPolicy := preload("res://scripts/render/pixel_world_view.gd")
const SUPPORTED_SIZES: Array[Vector2i] = [Vector2i(240, 135), Vector2i(480, 270), Vector2i(960, 540)]
const DEFAULT_SIZE := Vector2i(480, 270)

@onready var view: SubViewportContainer = %WorldView
@onready var viewport: SubViewport = %WorldViewport

var policy := ViewPolicy.new()
var tactical := false
var radius := -1.0 ## 아직 고도를 받지 못했으면 음수(기본 480×270)
var requested := DEFAULT_SIZE
var world_size := DEFAULT_SIZE
var output_scale := 1
var display_rect := Rect2i()
## 0이 아니면 창 크기 대신 이 물리 출력 크기로 배치한다(테스트·캡처용).
var output_override := Vector2i.ZERO

func _ready() -> void:
	view.stretch = false
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	get_viewport().size_changed.connect(relayout)
	relayout()

# ── 명령 (연결은 bootstrap) ─────────────────────────────────────────────
func on_altitude_changed(r: float, _theta: float) -> void:
	radius = r
	_update_requested()

func set_tactical(on: bool) -> void:
	tactical = on
	_update_requested()

func set_output_override(size: Vector2i) -> void:
	output_override = size
	relayout()

func _update_requested() -> void:
	var next := DEFAULT_SIZE if radius < 0.0 else policy.requested_size(radius, tactical)
	if next != requested:
		requested = next
		relayout()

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
	var layout := ViewPolicy.layout(requested, physical_output_size())
	var changed: bool = layout.world_size != world_size or layout.scale != output_scale or layout.rect != display_rect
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

## 물리 화면 점이 월드 표시 사각형 안인지(여백 클릭 무시용)
func has_screen_point(screen_px: Vector2) -> bool:
	return Rect2(display_rect).has_point(screen_px)
