class_name ShelterAssembly
extends Node2D

## 키 제한 쉘터 그림 조립(바닥 + 천장 + 게이트 표시). 담당: hl-godot-architect. 그림·계약: hl-pixel-artist
## (tina/assets/shelter/MANIFEST.md, 사본 res://assets/imported/shelter/shelter.json).
## 규칙(1:1 정수 px, Nearest, 비정수 배율 없음 — 원칙 3):
##   좌·우 캡 16px 고정, 가운데 24px 몸통을 (W-32)//24회 반복, 남는 (W-32)%24열은 몸통 왼쪽부터 잘라 오른쪽 캡 앞에.
##   바닥 타일 좌상단 y=0(윗면 = 접촉선), 천장 타일 좌상단 y=-H-14(아랫변 = -H). 게이트는 천장 캡 위에 통과/초과 중 하나.
## 원점: centered=true(기본)면 바닥 윗면 가운데(OrbitPlatform 원점과 같음), false면 바닥 윗면 왼쪽 끝(shelter.json).
## 물리 판정은 하지 않는다. set_clearance(can_enter, compressed)는 bootstrap이 권위 판정값으로 부른다
## (render shelter_gate_visual.gd와 같은 시그니처). clearance·width는 물리 값(정수 논리 px)을 그대로 받는다.

const CONTRACT_PATH := "res://assets/imported/shelter/shelter.json"
const SHEET_PATH := "res://assets/imported/shelter/shelter_sheet.png"
const TILE_H := 14
const CAP_W := 16
const BODY_W := 24

@export_range(32, 512) var width := 129: ## W: 밟는 윗면 폭(논리 px). 계약 검증 범위 96~168
	set(value):
		width = maxi(value, CAP_W * 2)
		queue_redraw()
@export_range(1, 256) var clearance := 21: ## H: 통과 높이(논리 px). 물리가 정한다
	set(value):
		clearance = maxi(value, 1)
		queue_redraw()
@export var centered := true:
	set(value):
		centered = value
		queue_redraw()

var can_enter := true
var compressed := false
var _sheet: Texture2D
var _tiles := {} ## 이름 → Rect2i (시트 안 유효 사각형)

func _init() -> void:
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_load_contract()

func _load_contract() -> void:
	var text := FileAccess.get_file_as_string(CONTRACT_PATH)
	var data: Variant = JSON.parse_string(text) if not text.is_empty() else null
	if not (data is Dictionary and data.has("tiles")):
		push_error("ShelterAssembly: 조립 계약을 읽을 수 없음 %s" % CONTRACT_PATH)
		return
	for tile_name in data.tiles:
		var r: Array = data.tiles[tile_name].atlas_rect
		_tiles[StringName(tile_name)] = Rect2i(int(r[0]), int(r[1]), int(r[2]), int(r[3]))
	_sheet = load(SHEET_PATH) as Texture2D

func is_ready_to_draw() -> bool:
	return _sheet != null and not _tiles.is_empty()

func set_clearance(allowed: bool, under_pressure := false) -> void:
	can_enter = allowed
	compressed = under_pressure
	queue_redraw()

## 그릴 타일 목록(원점 기준 정수 좌표). 각 항목: {tile: StringName, dest: Rect2i, src: Rect2i}. 테스트도 이 함수를 쓴다.
func tile_layout() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if _tiles.is_empty():
		return out
	var left_x := -floori(width / 2.0) if centered else 0
	var rows := [[&"floor", 0], [&"ceiling", -clearance - TILE_H]]
	for row in rows:
		var prefix: String = row[0]
		var y: int = row[1]
		_add(out, StringName(prefix + "_left"), Vector2i(left_x, y), CAP_W)
		var repeat := (width - CAP_W * 2) / BODY_W
		var rest := (width - CAP_W * 2) % BODY_W
		for i in repeat:
			_add(out, StringName(prefix + "_body"), Vector2i(left_x + CAP_W + i * BODY_W, y), BODY_W)
		if rest > 0:
			_add(out, StringName(prefix + "_body"), Vector2i(left_x + CAP_W + repeat * BODY_W, y), rest)
		_add(out, StringName(prefix + "_right"), Vector2i(left_x + width - CAP_W, y), CAP_W)
	var gate := "gate_pass_" if can_enter else "gate_over_"
	var ceiling_y := -clearance - TILE_H
	_add(out, StringName(gate + "left"), Vector2i(left_x, ceiling_y), CAP_W)
	_add(out, StringName(gate + "right"), Vector2i(left_x + width - CAP_W, ceiling_y), CAP_W)
	return out

func _add(out: Array[Dictionary], tile: StringName, at: Vector2i, columns: int) -> void:
	var src: Rect2i = _tiles[tile]
	src.size.x = mini(columns, src.size.x)
	out.append({"tile": tile, "dest": Rect2i(at, Vector2i(src.size.x, TILE_H)), "src": src})

func _draw() -> void:
	if not is_ready_to_draw():
		return
	for item in tile_layout():
		draw_texture_rect_region(_sheet, Rect2(item.dest), Rect2(item.src))
