class_name PlayerState
extends Node2D

## 플레이어가 보유한 재화의 단일 변경 지점입니다.
## 다른 시스템은 직접 필드를 변경하지 않고 아래 명령 메서드를 사용합니다.
signal ether_changed(current, capacity)
signal star_essence_changed(current)
signal color_energy_changed(energies: Dictionary)
signal encounter_material_changed(current: int)
const MATERIAL_IDS := ["a", "b", "c", "d"]

const COLOR_ENERGY_ORDER: Array[String] = ["blue", "red", "yellow", "green", "orange", "purple"]
const COLOR_ENERGY_INFO := {
	"blue": {"name": "파랑", "description": "차분함과 집중의 색채 에너지", "color": Color("4da6ff")},
	"red": {"name": "빨강", "description": "열정과 추진력의 색채 에너지", "color": Color("ff5c5c")},
	"yellow": {"name": "노랑", "description": "영감과 활기의 색채 에너지", "color": Color("ffd84d")},
	"green": {"name": "녹색", "description": "회복과 조화의 색채 에너지", "color": Color("#62d67a")},
	"orange": {"name": "주황", "description": "창의와 모험의 색채 에너지", "color": Color("ff9b4d")},
	"purple": {"name": "보라", "description": "직관과 신비의 색채 에너지", "color": Color("a978ff")},
}

var ether = 0
var ether_capacity = 2000
var star_essence = 0
var encounter_materials: Dictionary = {"a": 0, "b": 0, "c": 0, "d": 0}
var encounter_material: int:
	get:
		var total := 0
		for id in MATERIAL_IDS:
			total += get_encounter_material(id)
		return total
@export var color_energy: Dictionary = {
	"blue": 0,
	"red": 0,
	"yellow": 0,
	"green": 0,
	"orange": 0,
	"purple": 0,
}

func credit_ether(amount):
	if EconomyNumber.compare(amount, 0) <= 0:
		return 0
	var credited = EconomyNumber.minimum(amount, EconomyNumber.subtract(ether_capacity, ether))
	ether = EconomyNumber.add(ether, credited)
	ether_changed.emit(ether, ether_capacity)
	return credited

func has_ether(amount) -> bool:
	return EconomyNumber.compare(ether, amount) >= 0

func try_spend_ether(amount) -> bool:
	if EconomyNumber.compare(amount, 0) < 0 or not has_ether(amount):
		return false
	ether = EconomyNumber.subtract(ether, amount)
	ether_changed.emit(ether, ether_capacity)
	return true

func credit_star_essence(amount) -> void:
	if EconomyNumber.compare(amount, 0) <= 0:
		return
	star_essence = EconomyNumber.add(star_essence, amount)
	star_essence_changed.emit(star_essence)

func has_star_essence(amount) -> bool:
	return EconomyNumber.compare(star_essence, amount) >= 0

func try_spend_star_essence(amount) -> bool:
	if EconomyNumber.compare(amount, 0) < 0 or not has_star_essence(amount):
		return false
	star_essence = EconomyNumber.subtract(star_essence, amount)
	star_essence_changed.emit(star_essence)
	return true

func credit_color_energy(reward: Dictionary) -> bool:
	if not _is_valid_color_energy_amounts(reward):
		push_warning("정의되지 않은 색채 에너지 보상입니다: %s" % reward)
		return false
	var changed := false
	for color_id in reward:
		var amount := int(reward[color_id])
		if amount <= 0:
			continue
		color_energy[color_id] = int(color_energy.get(color_id, 0)) + amount
		changed = true
	if changed:
		color_energy_changed.emit(color_energy.duplicate())
	return changed

func has_color_energy(cost: Dictionary) -> bool:
	if not _is_valid_color_energy_amounts(cost):
		return false
	for color_id in cost:
		if int(color_energy.get(color_id, 0)) < int(cost[color_id]):
			return false
	return true

func try_spend_color_energy(cost: Dictionary) -> bool:
	if not has_color_energy(cost):
		return false
	for color_id in cost:
		color_energy[color_id] = int(color_energy[color_id]) - int(cost[color_id])
	color_energy_changed.emit(color_energy.duplicate())
	return true

## 회수한 항해 소재를 보유량에 추가합니다.
func credit_encounter_material(amount: int, id: String = "a") -> void:
	if amount > 0 and MATERIAL_IDS.has(id):
		encounter_materials[id] = get_encounter_material(id) + amount
		encounter_material_changed.emit(encounter_material)

func get_encounter_material(id: String) -> int:
	return int(encounter_materials.get(id, 0))

## 시설 파츠에 필요한 종류와 수량을 확인한 뒤 차감합니다.
func try_spend_encounter_material(id: String, amount: int) -> bool:
	if not MATERIAL_IDS.has(id) or amount <= 0 or get_encounter_material(id) < amount:
		return false
	encounter_materials[id] = get_encounter_material(id) - amount
	encounter_material_changed.emit(encounter_material)
	return true

func publish_snapshot() -> void:
	ether_changed.emit(ether, ether_capacity)
	star_essence_changed.emit(star_essence)
	color_energy_changed.emit(color_energy.duplicate())
	encounter_material_changed.emit(encounter_material)

func export_state() -> Dictionary:
	return {
		"ether": ether,
		"star_essence": star_essence,
		"color_energy": color_energy.duplicate(),
		"encounter_materials": encounter_materials.duplicate(),
	}

func import_state(state: Dictionary) -> void:
	ether = EconomyNumber.minimum(EconomyNumber.from_save(state.get("ether", ether)), ether_capacity)
	star_essence = EconomyNumber.from_save(state.get("star_essence", star_essence))
	var materials: Dictionary = state.get("encounter_materials", {})
	var legacy := maxi(0, int(state.get("encounter_material", 0)))
	for index in MATERIAL_IDS.size():
		var id: String = MATERIAL_IDS[index]
		encounter_materials[id] = maxi(0, int(materials.get(id, floori(legacy / 4.0) + int(index < legacy % 4))))
	var saved_energy: Dictionary = state.get("color_energy", {})
	for color_id in COLOR_ENERGY_ORDER:
		color_energy[color_id] = maxi(0, int(saved_energy.get(color_id, color_energy.get(color_id, 0))))

func _is_valid_color_energy_amounts(amounts: Dictionary) -> bool:
	for color_id in amounts:
		if not COLOR_ENERGY_ORDER.has(str(color_id)) or int(amounts[color_id]) < 0:
			return false
	return true
