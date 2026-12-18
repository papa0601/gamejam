class_name SkinCatalog
extends Resource

const MODULE_IDS := [&"collector_lens", &"photo_panel", &"radio_telescope", &"cohesion_module"]
@export var entries: Dictionary = {}
@export var default_ship: StringName = &"ship.default"
@export var default_modules: Dictionary = {}
var _cache: Dictionary = {}

func _resolve(key: StringName) -> Resource:
	if _cache.has(key):
		return _cache[key]
	var path: String = entries.get(key, "")
	if path.is_empty() or not ResourceLoader.exists(path):
		return null
	var definition := load(path)
	if not (definition is ShipSkinDefinition or definition is ModuleSkinDefinition):
		return null
	if definition.skin_id != key or not definition.is_valid():
		return null
	_cache[key] = definition
	return definition

func get_ship(key: StringName) -> ShipSkinDefinition:
	return _resolve(key) as ShipSkinDefinition

func get_module(key: StringName, module_id: StringName) -> ModuleSkinDefinition:
	var definition := _resolve(key) as ModuleSkinDefinition
	return definition if definition != null and definition.module_id == module_id else null
