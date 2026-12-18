extends CanvasLayer

signal toggled(open: bool)
signal route_requested(planet: CsvPlanetData)
signal exploration_requested
signal restoration_requested(piece: MemoryPiece)
signal credit_requested(kind: String, id: String, amount: Variant)
signal part_level_requested(kind: String, id: StringName, label: String, level: int)

@onready var _overlay: ColorRect = $Overlay
@onready var _card: PanelContainer = $Overlay/Center/Panel
@onready var _open_button: Button = $OpenPanel
@onready var _planets: OptionButton = %Planets
@onready var _pieces: OptionButton = %Pieces
@onready var _currencies: OptionButton = %Currencies
@onready var _amount: LineEdit = %Amount
@onready var _parts: OptionButton = %Parts
@onready var _part_level: LineEdit = %PartLevel

func _ready() -> void:
	_overlay.resized.connect(_center_card)
	_card.resized.connect(_center_card)
	_center_card()
	_open_button.pressed.connect(set_open.bind(true))
	%Close.pressed.connect(set_open.bind(false))
	%OpenRoute.pressed.connect(func() -> void: route_requested.emit(_planets.get_selected_metadata()))
	%FinishExploration.pressed.connect(func() -> void: exploration_requested.emit())
	%Restore.pressed.connect(func() -> void: restoration_requested.emit(_pieces.get_selected_metadata()))
	%Credit.pressed.connect(_request_credit)
	_amount.text_submitted.connect(func(_value: String) -> void: _request_credit())
	_currencies.item_selected.connect(_update_credit_button)
	%SetPartLevel.pressed.connect(_request_part_level)
	_part_level.text_submitted.connect(func(_value: String) -> void: _request_part_level())
	_parts.item_selected.connect(_show_selected_part_level)
	_add_currency("에테르", "ether")
	_add_currency("별빛 정수", "essence")
	_currencies.select(1)
	_update_credit_button(1)
	for id in PlayerState.COLOR_ENERGY_ORDER:
		_add_currency("색채 에너지 · %s" % PlayerState.COLOR_ENERGY_INFO[id].name, "color", id)
	for id in PlayerState.MATERIAL_IDS:
		_add_currency("항해 소재 · %s" % id.to_upper(), "material", id)

func _input(event: InputEvent) -> void:
	if OS.is_debug_build() and event is InputEventKey and event.pressed and not event.echo and event.get_keycode_with_modifiers() == KEY_F4:
		set_open(not _overlay.visible)
		get_viewport().set_input_as_handled()

func set_open(open: bool) -> void:
	_overlay.visible = open
	_open_button.visible = not open
	if open:
		%Close.grab_focus()
	toggled.emit(open)

## 표시용 참조를 갱신하고 이전 선택이 남아 있으면 유지합니다.
func show_state(planets: Array[CsvPlanetData], pieces: Array[MemoryPiece], exploration: String, can_explore: bool) -> void:
	var selected_planet = _planets.get_selected_metadata()
	_planets.clear()
	for planet in planets:
		_add_option(_planets, "%s · %s" % [planet.display_name, planet.planet_id], planet)
		if planet == selected_planet:
			_planets.select(_planets.item_count - 1)
	var selected_piece = _pieces.get_selected_metadata()
	_pieces.clear()
	for piece in pieces:
		if piece.restored:
			continue
		_add_option(_pieces, "%s · Lv.%d · %d/%d" % [piece.display_name(), piece.level, piece.restoration, piece.restoration_requirement], piece)
		if piece == selected_piece:
			_pieces.select(_pieces.item_count - 1)
	_set_empty_option(_planets, %OpenRoute, "모든 행성 항로 개방")
	_set_empty_option(_pieces, %Restore, "복원할 기억 없음")
	%Exploration.text = exploration
	%FinishExploration.disabled = not can_explore

func show_result(message: String) -> void:
	%Result.text = message

## 파츠별 현재 레벨과 상한을 표시하고 선택을 유지합니다.
func show_parts(parts: Array[Dictionary]) -> void:
	var previous: Variant = _parts.get_selected_metadata()
	_parts.clear()
	for part in parts:
		_add_option(_parts, part.label, part)
		if previous is Dictionary and part.kind == previous.kind and part.id == previous.id:
			_parts.select(_parts.item_count - 1)
	_set_empty_option(_parts, %SetPartLevel, "설정할 파츠 없음")
	_show_selected_part_level(_parts.selected)

func _show_selected_part_level(index: int) -> void:
	var part: Variant = _parts.get_item_metadata(index)
	_part_level.editable = part is Dictionary
	_part_level.text = str(part.level) if part is Dictionary else ""
	_part_level.tooltip_text = "현재 Lv.%d / 최대 Lv.%d" % [part.level, part.max_level] if part is Dictionary else ""

func _request_part_level() -> void:
	var part: Variant = _parts.get_selected_metadata()
	if not part is Dictionary:
		return
	var value := _part_level.text.strip_edges()
	if not value.is_valid_int() or int(value) < 0 or int(value) > int(part.max_level):
		show_result("현재 상한 Lv.%d 이하의 정수를 입력하세요." % part.max_level)
		return
	part_level_requested.emit(part.kind, part.id, part.label, int(value))

func _update_credit_button(index: int) -> void:
	%Credit.text = "정수 지급" if _currencies.get_item_metadata(index).kind == "essence" else "재화 지급"

func _set_empty_option(options: OptionButton, button: Button, empty_text: String) -> void:
	var empty := options.item_count == 0
	options.disabled = empty
	button.disabled = empty
	if empty:
		options.add_item(empty_text)

func _add_option(options: OptionButton, label: String, value: Variant) -> void:
	options.add_item(label)
	options.set_item_metadata(options.item_count - 1, value)

func _add_currency(label: String, kind: String, id := "") -> void:
	_add_option(_currencies, label, {"kind": kind, "id": id})

func _request_credit() -> void:
	var currency: Dictionary = _currencies.get_selected_metadata()
	var value := _amount.text.strip_edges().trim_prefix("+")
	if value.length() <= 14 and value.is_valid_int() and int(value) > 0:
		credit_requested.emit(currency.kind, currency.id, int(value))
		return
	if currency.kind in ["ether", "essence"]:
		var amount = EconomyNumber.from_save(value.to_lower())
		if amount is String:
			credit_requested.emit(currency.kind, currency.id, amount)
			return
		show_result("양의 정수(최대 14자리) 또는 1e18 형식으로 입력하세요.")
	else:
		show_result("지급량은 양의 정수로 최대 14자리까지 입력하세요.")

func _center_card() -> void:
	_card.position = ((_overlay.size - _card.size) * 0.5).snapped(Vector2(4.0, 4.0))
