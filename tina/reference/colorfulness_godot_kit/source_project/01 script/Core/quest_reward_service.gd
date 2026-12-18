class_name QuestRewardService
extends RefCounted

var player_state: PlayerState

func _init(state: PlayerState) -> void:
	player_state = state

## 보상 정의를 먼저 검증하고 PlayerState 명령으로 한 번만 지급합니다.
func apply(reward_kind: String, amount: int) -> bool:
	if reward_kind == "none":
		return amount == 0
	if reward_kind != "star_essence" or amount <= 0 or player_state == null:
		return false
	player_state.credit_star_essence(amount)
	return true
