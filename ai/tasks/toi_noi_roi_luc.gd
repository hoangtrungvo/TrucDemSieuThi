@tool
extends BTAction
# Đi tới chỗ thấy (hoặc nghe) lần cuối, tới nơi thì chuyển sang lục tìm.

@export var theo_tieng := false

func _generate_name() -> String:
	return "Đi tới chỗ nghe thấy" if theo_tieng else "Dí theo"

func _tick(delta: float) -> Status:
	if not agent.walk(delta):
		return RUNNING
	agent.begin_search(agent.heard_at if theo_tieng else agent.last_seen)
	return SUCCESS
