extends SceneTree
# Tạo lại ai/con_ma.tres từ đầu. CHẠY LẠI SẼ GHI ĐÈ những gì sửa tay trong tab LimboAI.

func _init() -> void:
	var root_task := BTDynamicSelector.new()   # nhánh trên được ưu tiên
	root_task.add_child(_branch("Dí", _task("nhin_thay"), _task("toi_noi_roi_luc")))
	root_task.add_child(_branch("Nghe", _task("dang_o_che_do", {"che_do": "nghe"}), _task("toi_noi_roi_luc", {"theo_tieng": true})))
	root_task.add_child(_branch("Lục tìm", _task("dang_o_che_do", {"che_do": "tim"}), _task("luc_tim")))
	root_task.add_child(_task("di_tuan"))
	var tree := BehaviorTree.new()
	tree.description = "Não con ma: dí > nghe > lục tìm > đi tuần"
	tree.set_root_task(root_task)
	var err := ResourceSaver.save(tree, "res://ai/con_ma.tres")
	print("LUU ", err)
	quit(err)

func _task(file: String, values := {}) -> BTTask:
	var t: BTTask = load("res://ai/tasks/%s.gd" % file).new()
	for key in values:
		t.set(key, values[key])
	return t

func _branch(title: String, condition: BTTask, action: BTTask) -> BTSequence:
	var s := BTSequence.new()
	s.custom_name = title
	s.add_child(condition)
	s.add_child(action)
	return s
