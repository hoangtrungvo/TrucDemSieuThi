extends SceneTree

func _init() -> void:
	_run()

func _run() -> void:
	var dir := OS.get_cmdline_user_args()[0]
	var g = load("res://main.tscn").instantiate()
	root.add_child(g)
	for i in 10:
		await physics_frame
	g.set_physics_process(false)
	while g.monsters.size() > 1:
		g.monsters.pop_back().free()
	# đứng lối này, nhìn nó đi ở lối bên kia kệ
	g.player.position = Vector3(10, 0, 18)
	g.player.rotation.y = 0.0
	g.camera.rotation.x = 0.12
	g.monster.position = Vector3(8, 0, 10)
	g.monster.rotation.y = PI / 2
	for i in 20:
		await process_frame
	root.get_texture().get_image().save_png(dir + "/st_qua_ke.png")
	for shot in [["quai", 2.8], ["xa", 9.0]]:
		g.player.position = Vector3(2, 0, 10)
		g.player.rotation.y = -PI / 2
		g.camera.rotation.x = 0.0
		g.monster.position = Vector3(2 + shot[1], 0, 10)
		g.monster.rotation.y = -PI / 2
		for i in 20:
			await process_frame
		root.get_texture().get_image().save_png(dir + "/st_" + shot[0] + ".png")
	# từng tư thế, nhìn nghiêng ba phần tư
	g.player.position = Vector3(2, 0, 10)
	g.player.rotation.y = -PI / 2
	g.camera.rotation.x = 0.15
	g.banner.visible = false
	g.monster.position = Vector3(8, 0, 10)
	g.monster.rotation.y = -PI / 2 + 0.8
	for mode in ["tuan", "nghe", "tim", "duoi"]:
		for i in 90:
			g.monster.body.blend(mode, 0.053 if mode == "duoi" else 0.018, 1.0 / 60.0)
		for i in 6:
			await process_frame
		root.get_texture().get_image().save_png(dir + "/pose_" + mode + ".png")
	g.camera.rotation.x = 0.0
	g.start_scare("chet")
	for i in 6:
		await process_frame
	root.get_texture().get_image().save_png(dir + "/pose_hu.png")
	quit()
