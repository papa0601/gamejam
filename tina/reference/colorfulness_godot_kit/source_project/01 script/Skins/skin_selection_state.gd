class_name SkinSelectionState
extends RefCounted

## 유효한 외형 선택이 바뀌었을 때 표시와 저장을 갱신합니다.
signal skin_changed
var catalog: SkinCatalog
var ship: StringName
var modules: Dictionary = {}

func _init(source: SkinCatalog) -> void:
	catalog = source
	import_state({})

## 알 수 없는 키는 현재 선택을 유지하고 실패를 반환합니다.
func set_ship_skin(key: StringName) -> bool:
	if catalog.get_ship(key) == null:
		return false
	if ship != key:
		ship = key
		skin_changed.emit()
	return true

## 모듈 종류가 일치하는 스킨만 선택할 수 있습니다.
func set_module_skin(module_id: StringName, key: StringName) -> bool:
	if catalog.get_module(key, module_id) == null:
		return false
	if modules.get(module_id) != key:
		modules[module_id] = key
		skin_changed.emit()
	return true

func export_state() -> Dictionary:
	return {"ship": ship, "modules": modules.duplicate()}

## 구버전 저장과 없어진 키는 해당 항목만 기본 외형으로 복원합니다.
func import_state(state: Dictionary) -> void:
	var value = state.get("ship", catalog.default_ship)
	var key := StringName(value) if value is String or value is StringName else catalog.default_ship
	ship = key if catalog.get_ship(key) != null else catalog.default_ship
	var saved = state.get("modules", {})
	for id in SkinCatalog.MODULE_IDS:
		value = saved.get(id, catalog.default_modules[id]) if saved is Dictionary else catalog.default_modules[id]
		key = StringName(value) if value is String or value is StringName else StringName(catalog.default_modules[id])
		modules[id] = key if catalog.get_module(key, id) != null else catalog.default_modules[id]
	skin_changed.emit()
