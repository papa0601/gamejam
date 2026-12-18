extends Sprite2D

const MODULE_SCENE := preload("res://05 components/spaceship/spaceship_module.tscn")
var upgrades: SpaceshipUpgradeSystem
var selection: SkinSelectionState
var module_views: Dictionary = {}
var ship_definition: ShipSkinDefinition

## 조립자가 선택 상태를 전달하고 변경 신호를 연결합니다.
func setup_modules(system: SpaceshipUpgradeSystem, skins: SkinSelectionState) -> void:
	upgrades = system
	selection = skins
	for id in SkinCatalog.MODULE_IDS:
		if not module_views.has(id):
			var view := MODULE_SCENE.instantiate()
			view.name = id
			add_child(view)
			module_views[id] = view
	apply_skins()

## 정적 정의를 교체해도 모듈 인스턴스와 장착 원점은 유지합니다.
func apply_skins() -> void:
	ship_definition = selection.catalog.get_ship(selection.ship)
	texture = ship_definition.texture
	centered = false
	offset = -Vector2(ship_definition.origin)
	scale = Vector2(4, 4)
	position = position.snapped(Vector2(4, 4))
	for id in SkinCatalog.MODULE_IDS:
		var view: Node2D = module_views[id]
		view.position = Vector2(ship_definition.module_mounts[id]) - Vector2(ship_definition.origin)
		view.apply_skin(selection.catalog.get_module(selection.modules[id], id))
	refresh_modules()

## 구매·복원 시 이미지와 광원의 표시를 함께 갱신합니다.
func refresh_modules() -> void:
	for id in module_views:
		module_views[id].visible = upgrades.get_level(id) > 0

func get_landing_anchor_global() -> Vector2:
	return to_global(Vector2(ship_definition.landing_anchor - ship_definition.origin))
