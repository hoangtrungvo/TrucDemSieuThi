extends SceneTree

var fails := 0

func _init() -> void:
	_run()

func check(ok: bool, what: String) -> void:
	print(("OK   " if ok else "SAI  ") + what)
	if not ok:
		fails += 1

func frames(n: int) -> void:
	for i in n:
		await physics_frame

func solo(g) -> void:
	while g.monsters.size() > 1:
		g.monsters.pop_back().free()

func _run() -> void:
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await frames(5)
	solo(g)
	var m = g.monster
	check(m.brain.get_tree_instance() != null, "não chạy bằng cây LimboAI")
	check(m.anim != null and m.anim.is_playing(), "quái có động tác đang chạy")
	var body: AABB = m.shown_box("*")
	var mid := body.get_center()
	check(Vector2(mid.x, mid.z).length() < 0.1 and absf(body.position.y) < 0.05, "hình quái đứng đúng chỗ, chân chạm sàn")
	check(m.face.y > m.height * 0.7 and body.grow(0.05).has_point(m.face), "biết mặt quái ở đâu (cao %.1f m)" % m.face.y)
	var reach := true
	for s in g.shelves:
		var ok := false
		for c in g.free_cells:
			if g.cell_pos(c).distance_to(s.pos) < g.CELL * 1.25 and not g.route(g.player_at(), g.cell_pos(c)).is_empty():
				ok = true
		reach = reach and ok
	check(g.shelves.size() == 7 and reach, "kệ trống nào cũng đi tới được (%d kệ)" % g.shelves.size())
	check(not g.clear_line(g.cell_pos(Vector2i(1, 1)), g.cell_pos(Vector2i(7, 1))), "kệ che được tầm nhìn")

	var start: Vector3 = g.player.position
	g.bot_move = Vector2(1, 0)
	await frames(60)
	g.bot_move = Vector2.ZERO
	var walked: float = start.distance_to(g.player.position)
	check(walked > 1.5 and walked < 2.5, "đi chậm: %.1f m mỗi giây" % walked)

	g.player.position = Vector3(2, 0, 2)
	m.position = Vector3(10, 0, 2)
	m.rotation.y = -PI / 2
	await frames(20)
	check(m.chasing, "nhìn thẳng thì quái đuổi")
	await frames(600)
	check(g.state == "chet" and g.scares == 1 and g.scare == "", "đứng yên thì bị tóm, có cú hù")

	g.free()
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await frames(5)
	solo(g)
	m = g.monster
	g.player.position = Vector3(2, 0, 2)
	m.position = Vector3(2, 0, 16)
	check(not m.hear(g.player_at(), g.NOISE_QUIET_STOCK) and m.mode == "tuan", "ở xa thì không nghe tiếng rón rén")
	m.position = Vector3(10, 0, 2)
	m.rotation.y = PI / 2
	m.reset_mind()
	m.sees_off = true
	g.bot_sneak = true
	g.bot_move = Vector2(1, 0)
	await frames(30)
	check(m.mode != "nghe", "đi rón rén thì nó không nghe")
	g.bot_sneak = false
	m.reset_mind()
	m.rest = 0.0
	m.position = Vector3(8, 0, 2)
	m.rotation.y = PI / 2
	await frames(30)
	g.bot_move = Vector2.ZERO
	check(m.mode == "nghe", "đi thường thì nó nghe và lần tới")
	# trốn đi chỗ khác: nó tới chỗ nghe được rồi lục quanh
	g.player.position = Vector3(26, 0, 24)
	var seen_modes := {}
	for k in 6000:
		if seen_modes.has("tim") and m.mode == "tuan":
			break
		await physics_frame
		seen_modes[m.mode] = true
	check(seen_modes.has("tim") and m.mode == "tuan", "không thấy gì thì lục tìm rồi đi tuần lại")
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await frames(5)
	solo(g)
	solo(g)
	m = g.monster
	m.rest = 999.0
	for i in 2:
		g.restock(i, 3.0)
	await frames(100)
	check(g.scare == "truoc", "xếp xong kệ thứ 2 thì mất điện và bị hù")
	await frames(200)
	check(g.scare == "" and g.state == "choi" and m.at().distance_to(g.player_at()) > 8.0, "hù xong nó đi ra xa, chơi tiếp")
	for i in range(2, g.shelves.size()):
		g.restock(i, 3.0)
	check(g.state == "thang", "xếp đủ kệ thì thắng")

	g.free()
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	await frames(5)
	check(g.monsters.size() == 2, "vào ca có đúng 2 con")
	solo(g)
	m = g.monster
	g.player.position = Vector3(2, 0, 2)
	m.position = Vector3(10, 0, 2)
	m.rotation.y = -PI / 2
	m.notice()
	m.rest = 0.0
	var from: Vector3 = m.position
	await frames(60)
	check(from.distance_to(m.position) > 2.8, "lúc dí thì chạy: %.1f m mỗi giây" % from.distance_to(m.position))
	print("Số lỗi: %d" % fails)
	quit(1 if fails > 0 else 0)
