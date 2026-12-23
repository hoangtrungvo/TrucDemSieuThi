@tool
extends BTAction

@export_range(0.0, 1.0) var hay_ve_gan := 0.4   # tỉ lệ mò về gần người chơi

func _generate_name() -> String:
	return "Đi vòng vòng (%d%% mò về gần bạn)" % roundi(hay_ve_gan * 100.0)

func _tick(delta: float) -> Status:
	if agent.path.is_empty() and agent.rest <= 0.0:
		agent.pick_patrol(hay_ve_gan)
	agent.walk(delta)
	return RUNNING
