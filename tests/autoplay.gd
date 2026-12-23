extends SceneTree
# Bot chơi như người: chỉ đi, quay đầu và giữ E. Né quái khi tìm đường.
# Sau kệ thứ 5 và cú hù cuối, nó cố tình đi về phía quái để quay cảnh bị tóm.

var g
var shots := ""
var taken := {}
var flee_for := 0.0
var flee_path := PackedVector2Array()

func _init() -> void:
	_run()

func shot(name: String) -> void:
	if shots != "" and not taken.has(name):
		taken[name] = true
		await process_frame
		root.get_texture().get_image().save_png("%s/auto_%s.png" % [shots, name])

# đường tránh các ô gần quái
func safe_route(to: Vector2) -> PackedVector2Array:
	var blocked: Array = []
	for c in g.free_cells:
		var d: float = 1000.0
		for m in g.monsters:
			d = minf(d, g.cell_pos(c).distance_to(m.at()))
		if d < 4.5 and g.cell_pos(c).distance_to(g.player_at()) > 1.5:
			g.grid.set_point_solid(c)
			blocked.append(c)
	var out: PackedVector2Array = g.route(g.player_at(), to)
	for c in blocked:
		g.grid.set_point_solid(c, false)
	return out

# ô dễ thoát nhất: xa tụi nó, khuất mắt, và đường tới đó không đụng mặt
func hide_route() -> PackedVector2Array:
	var best := PackedVector2Array()
	var best_score := -1000.0
	for c in g.free_cells:
		var p: Vector2 = g.cell_pos(c)
		if p.distance_to(g.player_at()) > 14.0:
			continue
		var score := 100.0
		for m in g.monsters:
			score = minf(score, p.distance_to(m.at()) + (0.0 if g.clear_line(m.at(), p) else 6.0))
		if score > best_score:
			var way := safe_route(p)
			if not way.is_empty():
				best = way
				best_score = score
	return best

func steer(target: Vector2) -> void:
	var d: Vector2 = target - g.player_at()
	var yaw := atan2(-d.x, -d.y)
	g.player.rotation.y = rotate_toward(g.player.rotation.y, yaw, 3.2 / 60.0)
	g.camera.rotation.x = 0.0
	g.bot_move = Vector2(0, -1) if absf(angle_difference(g.player.rotation.y, yaw)) < 0.35 else Vector2.ZERO

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var number := int(args[0]) if args.size() > 0 else 1
	shots = args[1] if args.size() > 1 else ""
	seed(number)
	g = load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 5:
		await physics_frame
	g.set_process_unhandled_input(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var frame := 0
	var note := ""
	while frame < 60 * 180 and g.state == "choi" or g.scare != "":
		frame += 1
		await physics_frame
		var now := "ke=%d quai=%s hu=%s" % [g.done, "/".join(g.monsters.map(func(m): return m.mode)), g.scare]
		if now != note:
			note = now
			print("T %5.1f %s" % [frame / 60.0, now])
		if g.scare != "":
			Input.action_release("xep")
			g.bot_move = Vector2.ZERO
			if g.scare_t > (0.25 if g.scare == "chet" else 1.7):
				await shot("hu_%d_%s" % [g.scares, g.scare])
			continue
		if g.done >= 5 and g.scares >= 2:
			var way: PackedVector2Array = g.route(g.player_at(), g.nearest_monster().at())
			steer(way[0] if way.size() > 0 else g.nearest_monster().at())
			continue
		if g.scare_in > 0.0:
			Input.action_release("xep")
			g.bot_move = Vector2.ZERO
			continue
		g.bot_sneak = g.nearest_monster().at().distance_to(g.player_at()) < 11.0
		# có đứa đang dí (hoặc đứng sát) thì bỏ việc, chạy ra chỗ khuất nhất
		var danger = g.monsters.filter(func(m): return (m.chasing and m.at().distance_to(g.player_at()) < 12.0) or m.at().distance_to(g.player_at()) < 4.0)
		if not danger.is_empty():
			flee_for = 2.5
		if flee_for > 0.0:
			flee_for -= 1.0 / 60.0
			Input.action_release("xep")
			g.bot_sneak = false
			if frame % 20 == 0 or flee_path.is_empty():
				flee_path = hide_route()
			if not flee_path.is_empty():
				if g.player_at().distance_to(flee_path[0]) < 0.3:
					flee_path.remove_at(0)
				if not flee_path.is_empty():
					steer(flee_path[0])
			continue
		flee_path = PackedVector2Array()
		var i: int = g.near_shelf()
		if i >= 0:
			g.bot_move = Vector2.ZERO
			var d: Vector2 = g.shelves[i].pos - g.player_at()
			g.player.rotation.y = rotate_toward(g.player.rotation.y, atan2(-d.x, -d.y), 3.2 / 60.0)
			Input.action_press("xep")
			if g.shelves[i].progress > 0.5:
				await shot("xep")
			continue
		Input.action_release("xep")
		var best := PackedVector2Array()
		for s in g.shelves:
			if s.done:
				continue
			for c in g.free_cells:
				if g.cell_pos(c).distance_to(s.pos) < g.CELL * 1.1:
					var way := safe_route(g.cell_pos(c))
					if way.size() > 0 and (best.is_empty() or way.size() < best.size()):
						best = way
		if best.is_empty():
			g.bot_move = Vector2.ZERO
		else:
			var next := best[0]
			if g.player_at().distance_to(next) < 0.25 and best.size() > 1:
				next = best[1]
			steer(next)
	Input.action_release("xep")
	g.bot_move = Vector2.ZERO
	print("KQ seed=%d ke=%d hu=%d state=%s giay=%d" % [number, g.done, g.scares, g.state, frame / 60])
	for i in 150:
		await physics_frame
	quit()
