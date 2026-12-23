@tool
extends BTAction

func _generate_name() -> String:
	return "Lục quanh đó"

func _tick(delta: float) -> Status:
	if agent.path.is_empty() and agent.rest <= 0.0 and not agent.next_search():
		return SUCCESS
	agent.walk(delta)
	return RUNNING
