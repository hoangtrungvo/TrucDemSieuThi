@tool
extends BTCondition

@export var che_do := "nghe"

func _generate_name() -> String:
	return "Đang ở chế độ '%s'?" % che_do

func _tick(_delta: float) -> Status:
	return SUCCESS if agent.mode == che_do else FAILURE
