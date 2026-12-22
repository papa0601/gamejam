class_name SpriteBatch
extends Node2D

## [singularity3] 여러 스프라이트 조각을 노드 하나의 _draw로 그리는 공용 일괄 그리기 노드.
## 발판(GameScene.PlatformArt)과 고철 발판(Junk)처럼 "조각 수백 개 = 노드 수백 개"였던 표현을 노드 1개로 줄인다.
##
## 쓰는 법 (매 프레임):
##   batch.begin()
##   batch.add(quad, Transform2D(rot, Vector2(s, s), 0.0, pos), color)   # quad = AssetsData.frame_quad(...)
##   batch.commit()
## 내부 배열은 프레임마다 새로 만들지 않고 늘어난 길이를 그대로 재사용한다(_count만 되감는다).
## 화면 밖 조각은 add에서 버린다. 개별 노드는 엔진이 화면 밖을 걸러 주지만 노드 하나로 합치면 전부 그려지기 때문이다.
## 빛(가산)은 재질이 달라 따로 둔다: SpriteBatch.create(world, "이름", assets.add_material).
## 그리기 순서 = add 순서. 노드 자체의 위치·회전·배율·텍스처 필터는 부모(월드)를 그대로 따른다.

var _tex: Array[Texture2D] = []
var _src: Array[Rect2] = []
var _dst: Array[Rect2] = []
var _xf: Array[Transform2D] = []
var _col: PackedColorArray = PackedColorArray()
var _count: int = 0
var _drawn_count: int = -1
const SCREEN_MARGIN: float = 48.0  ## 카메라 흔들림·줌 여유(논리 px)
var _to_screen: Transform2D = Transform2D.IDENTITY
var _screen_scale: float = 1.0
var _half: Vector2 = Vector2(INF, INF)  ## 화면 절반 크기 + 여유
var _middle: Vector2 = Vector2.ZERO


static func create(parent: Node, label: String, blend: Material = null) -> SpriteBatch:
	var made: SpriteBatch = SpriteBatch.new()
	made.name = label
	made.material = blend
	parent.add_child(made)
	return made


## 이번 프레임 목록을 비운다(메모리는 유지).
## 화면 범위를 여기서 한 번 구하므로, 부모 위치·회전·배율을 정한 다음에 부른다.
func begin() -> void:
	_count = 0
	if is_inside_tree():
		_to_screen = get_global_transform_with_canvas()
		_screen_scale = maxf(_to_screen.x.length(), _to_screen.y.length())
		_middle = get_viewport_rect().size * 0.5
		_half = _middle + Vector2(SCREEN_MARGIN, SCREEN_MARGIN)


## at을 중심으로 반지름 extent 안의 그림이 화면에 걸릴 수 있는가
func sees(at: Vector2, extent: float) -> bool:
	var off: Vector2 = (_to_screen * at - _middle).abs()
	var wide: float = extent * _screen_scale
	return off.x < _half.x + wide and off.y < _half.y + wide


## 조각 하나를 더한다. quad = {"tex": Texture2D, "src": Rect2(시트 안 영역), "dst": Rect2(로컬 그리기 영역)}
func add(quad: Dictionary, xform: Transform2D, color: Color = Color.WHITE) -> void:
	add_raw(quad["tex"], quad["src"], quad["dst"], xform, color)


## 가로·세로 크기를 정해 가운데에 그린다(빛 번짐용. quad의 origin은 가운데여야 한다)
func add_sized(quad: Dictionary, at: Vector2, width: float, height: float, color: Color, rot: float = 0.0) -> void:
	var cell: Vector2 = (quad["dst"] as Rect2).size
	add_raw(quad["tex"], quad["src"], quad["dst"], Transform2D(rot, Vector2(width / cell.x, height / cell.y), 0.0, at), color)


func add_raw(tex: Texture2D, src: Rect2, dst: Rect2, xform: Transform2D, color: Color) -> void:
	if color.a <= 0.0 or not sees(xform.origin, dst.size.length() * maxf(xform.x.length(), xform.y.length())):
		return
	if _count == _tex.size():
		_tex.append(tex)
		_src.append(src)
		_dst.append(dst)
		_xf.append(xform)
		_col.append(color)
	else:
		_tex[_count] = tex
		_src[_count] = src
		_dst[_count] = dst
		_xf[_count] = xform
		_col[_count] = color
	_count += 1


## 목록을 확정하고 다시 그린다. 이번에도 아무것도 없고 지난번에도 없었으면 다시 그리지 않는다.
func commit() -> void:
	if _count == 0 and _drawn_count == 0:
		return
	_drawn_count = _count
	queue_redraw()


func size() -> int:
	return _count


func _draw() -> void:
	for i in range(_count):
		draw_set_transform_matrix(_xf[i])
		draw_texture_rect_region(_tex[i], _dst[i], _src[i], _col[i])
	draw_set_transform_matrix(Transform2D.IDENTITY)
