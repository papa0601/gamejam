class_name PlanetNPC
extends Node2D

## NPC 진행 상태는 씬에 저장하지 않습니다. 이 노드는 화자 정의와 월드 기준점만 소유합니다.
@export var definition: DialogueSpeaker
@export var bubble_anchor := Vector2(0, -12)
@export var visual_bounds := Rect2(-20, -12, 40, 12)

func get_bubble_position() -> Vector2:
	return to_global(bubble_anchor)
