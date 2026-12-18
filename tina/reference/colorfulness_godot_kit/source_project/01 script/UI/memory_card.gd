@tool
extends Button

@onready var sprite_slot: TextureRect = $Content/SpriteSlot

func _ready() -> void:
	sprite_slot.draw.connect(_draw_empty_sprite)

## 공유 카드에 표시만 주입합니다. 클릭의 의미와 기억 상태는 패널이 소유합니다.
func configure(texture: Texture2D, display_name: String, status: String, tooltip: String) -> void:
	$Content/SpriteSlot.texture = texture
	$Content/Name.text = display_name
	$Content/Status.text = status
	tooltip_text = tooltip

func _draw_empty_sprite() -> void:
	if sprite_slot.texture != null:
		return
	var slot_size := sprite_slot.custom_minimum_size
	var slot := Rect2(Vector2(floorf((sprite_slot.size.x - slot_size.x) / 8) * 4, 0), slot_size)
	sprite_slot.draw_rect(slot, Color("101827"))
	sprite_slot.draw_rect(slot, Color("43556b"), false, 1)
