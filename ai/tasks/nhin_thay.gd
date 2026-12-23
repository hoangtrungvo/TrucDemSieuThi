@tool
extends BTCondition
# Đang thấy người chơi, hoặc đang dí tới chỗ thấy lần cuối.

func _generate_name() -> String:
	return "Nhìn thấy / đang dí?"

func _tick(_delta: float) -> Status:
	if agent.sees():
		agent.notice()
		return SUCCESS
	return SUCCESS if agent.mode == "duoi" else FAILURE
