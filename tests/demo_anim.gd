extends SceneTree
# Đoạn demo hoạt ảnh: đi tuần, nghe, gào, lao tới, tóm.

func _init() -> void:
	_run()

func _run() -> void:
	seed(3)
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 10:
		await physics_frame
	g.set_physics_process(false)
	g.set_process_unhandled_input(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	while g.monsters.size() > 1:
		g.monsters.pop_back().free()
	var m = g.monster
	g.player.position = Vector3(2, 0, 10)
	g.player.rotation.y = -PI / 2
	g.camera.rotation.x = 0.12
	g.banner.visible = false
	m.position = Vector3(16, 0, 10)
	m.rotation.y = -PI / 2
	var dt := 1.0 / 60.0
	for part in [["tuan", 2.5, 1.5, false, "Đi tuần"], ["nghe", 1.5, 0.0, false, "Nghe thấy..."], ["duoi", 1.2, 0.0, true, "Gào"], ["duoi", 3.0, 3.6, false, "Lao tới"]]:
		g.info.text = part[4]
		if part[3]:
			m.voices.ren.play()
			g.sound.play("rit")
		for i in int(part[1] * 60):
			var before: Vector3 = m.position
			m.position.x = maxf(3.3, m.position.x - part[2] * dt)
			var moved: float = before.distance_to(m.position)
			m.body.blend(part[0], moved, dt, part[3])
			m.anim.speed_scale = 1.6 if part[2] < 2.0 else 4.0
			m.voices.di -= moved
			if m.voices.di <= 0.0:
				m.voices.di = 1.1
				m.voices.nang.play()
			await physics_frame
			if part[0] == "duoi" and not part[3] and m.position.x <= 3.35:
				break
	g.info.text = ""
	g.start_scare("chet")
	g.set_physics_process(true)
	for i in 110:
		await physics_frame
	quit()
