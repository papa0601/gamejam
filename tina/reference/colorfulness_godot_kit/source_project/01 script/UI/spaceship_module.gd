extends Node2D

## 받침대 접촉점을 원점으로 두고 원본 픽셀 좌표를 부모의 4배 변환으로 표시합니다.
func apply_skin(definition: ModuleSkinDefinition) -> void:
	var visual: Sprite2D = $Sprite2D
	visual.texture = definition.texture
	visual.region_rect = Rect2(definition.region)
	visual.position = -Vector2(definition.attachment_anchor)
	var lamp: PointLight2D = $PointLight2D
	lamp.enabled = definition.light != null
	if definition.light != null:
		var lighting := definition.light
		lamp.position = Vector2(lighting.center - definition.attachment_anchor)
		lamp.texture = lighting.texture
		lamp.color = lighting.color
		lamp.energy = lighting.energy
		lamp.texture_scale = lighting.texture_scale / 4.0
		lamp.height = lighting.height
