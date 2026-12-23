extends Node3D
# Siêu thị là một lưới ô 2 m. # = kệ, S = chỗ xuất phát, M = quái, E = kệ cần xếp.

const Monster := preload("res://scripts/monster.gd")
const Sound := preload("res://scripts/sound.gd")
# ô xuất phát và chiều cao của hai vị khách
const GUESTS := [[Vector2i(13, 1), 3.6], [Vector2i(1, 1), 4.0]]
const CELL := 2.0
const WALK := 2.2
const FACE_UP := 0.2       # nâng mặt quái lên giữa màn hình lúc hù (canh bằng ảnh chụp)
const SNEAK := 1.1
# tiếng động lan xa bao nhiêu mét (tính theo lối đi)
const NOISE_STEP := 6.0
const NOISE_STOCK := 9.0
const NOISE_QUIET_STOCK := 4.0
const MAP := [
	"###############",
	"#.....#......M#",
	"#.##E.#.###E#.#",
	"#.###.#.###.#.#",
	"#.###...###.#.#",
	"#.............#",
	"#.###.###.###.#",
	"#.#E..###..E#.#",
	"#.###.###.###.#",
	"#.............#",
	"#.###.#E#.###.#",
	"#.##E.###.E##.#",
	"#......S......#",
	"###############",
]
const LINES := [
	"Loa: 'Quý khách nào để quên đôi chân ở quầy rau, xin đến nhận.'",
	"Loa: 'Kệ đã đầy. Cảm ơn bạn. Đừng quay lại nhìn.'",
	"Loa: 'Nhân viên mới làm tốt lắm. Người trước cũng vậy.'",
	"Loa: 'Siêu thị đóng cửa từ năm 1998. Chúc mua sắm vui vẻ.'",
	"Loa: 'Khách cao trên hai mét không được hoàn tiền.'",
]

var grid := AStarGrid2D.new()
var free_cells: Array = []
var shelves: Array = []   # {pos, stock: Node3D, progress, done}
var player: CharacterBody3D
var camera: Camera3D
var monster: Monster       # con đầu tiên, hoặc con đang hù / vừa tóm
var monsters: Array = []
var sound: Sound
var info: Label
var banner: Label
var banner_time := 0.0
var state := "choi"       # choi, chet, thang
var done := 0
var step_left := 0.0
var clatter := 0.0        # đếm tới tiếng lạch cạch kế tiếp khi xếp hàng
var groan_in := 4.0
var clank_in := 9.0
var noise := 0.0          # thanh tiếng ồn trên màn hình
var bot_sneak := false
var beat := 0.0
var bot_move := Vector2.ZERO

var lamps: Array = []
var environment: Environment
var face_light: OmniLight3D
var scare_in := -1.0      # đếm ngược tới cú hù đã hẹn
var scare := ""           # "" = không hù; "truoc", "sau", "chet"
var scare_t := 0.0
var scare_yaw := 0.0
var scares := 0

func _ready() -> void:
	_bind("len", [KEY_W, KEY_UP])
	_bind("xuong", [KEY_S, KEY_DOWN])
	_bind("trai", [KEY_A])
	_bind("phai", [KEY_D])
	_bind("xoay_trai", [KEY_LEFT])
	_bind("xoay_phai", [KEY_RIGHT])
	_bind("xep", [KEY_E])
	_bind("ron_ren", [KEY_SHIFT])
	_bind("lai", [KEY_R])
	sound = Sound.new()
	add_child(sound)
	_world()
	for guest in GUESTS:
		_add_monster(cell_pos(guest[0]), guest[1]).rest = 8.0   # đầu ca còn đang đứng ngó
	_hud()
	say("Ca đêm đầu tiên. Xếp đầy mấy kệ trống (giữ E).\nWASD đi, giữ Shift đi rón rén. Nó thính lắm, đừng để khách nghe thấy.", 6.0)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _bind(action: String, keys: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)

func cell_pos(c: Vector2i) -> Vector2:
	return Vector2(c) * CELL

func to_cell(p: Vector2) -> Vector2i:
	return Vector2i(roundi(p.x / CELL), roundi(p.y / CELL))

func _mat(col: Color, glow := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = 0.85
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = col
		m.emission_energy_multiplier = glow
	return m

func _box(parent: Node, size: Vector3, at: Vector3, mat: Material) -> MeshInstance3D:
	var n := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	n.mesh = m
	n.material_override = mat
	n.position = at
	parent.add_child(n)
	return n

func _solid(size: Vector3, at: Vector3) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.position = at
	body.add_child(shape)
	add_child(body)

func _world() -> void:
	var w: int = MAP[0].length()
	var h := MAP.size()
	grid.region = Rect2i(0, 0, w, h)
	grid.cell_size = Vector2(CELL, CELL)
	grid.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	grid.update()

	var env := WorldEnvironment.new()
	env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR
	env.environment.background_color = Color("05070a")
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.environment.ambient_light_color = Color("9fb7a8")
	env.environment.ambient_light_energy = 0.32
	env.environment.fog_enabled = true
	env.environment.fog_mode = Environment.FOG_MODE_DEPTH
	env.environment.fog_depth_begin = 6.0
	env.environment.fog_depth_end = 26.0
	env.environment.fog_light_color = Color("0c1210")
	add_child(env)
	environment = env.environment

	var centre := Vector3((w - 1) * CELL / 2.0, 0, (h - 1) * CELL / 2.0)
	_box(self, Vector3(w * CELL, 0.2, h * CELL), centre + Vector3(0, -0.1, 0), _mat(Color("7d8078")))
	_box(self, Vector3(w * CELL, 0.2, h * CELL), centre + Vector3(0, 4.6, 0), _mat(Color("4a4d48")))
	_solid(Vector3(w * CELL, 0.2, h * CELL), centre + Vector3(0, -0.1, 0))

	var steel := _mat(Color("5b6470"))
	var goods := [_mat(Color("b23b3b")), _mat(Color("d8a13a")), _mat(Color("3f7f4c")), _mat(Color("3a62a8")), _mat(Color("c9c4b4"))]
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var marks: Array = []
	for y in h:
		for x in w:
			var ch: String = MAP[y][x]
			var c := Vector2i(x, y)
			var p := Vector3(x * CELL, 0, y * CELL)
			if ch == "#" or ch == "E":
				grid.set_point_solid(c)
				_solid(Vector3(CELL, 2.0, CELL), p + Vector3(0, 1.0, 0))
				for level in [0.15, 0.75, 1.35, 1.95]:
					_box(self, Vector3(CELL, 0.07, CELL), p + Vector3(0, level, 0), steel)
				_box(self, Vector3(0.5, 1.95, 0.5), p + Vector3(0, 0.98, 0), steel)
				if ch == "E":
					marks.append(c)
				else:
					_stock(self, p, goods, rng)
			else:
				free_cells.append(c)
			if ch == "S":
				_player(p)
	for c in marks:
		var p := Vector3(c.x * CELL, 0, c.y * CELL)
		var stock := Node3D.new()
		stock.visible = false
		add_child(stock)
		_stock(stock, p, goods, rng)
		var tag := _box(self, Vector3(CELL + 0.04, 0.12, CELL + 0.04), p + Vector3(0, 2.08, 0), _mat(Color("ffd23f"), 1.5))
		shelves.append({"pos": Vector2(p.x, p.z), "stock": stock, "tag": tag, "progress": 0.0, "done": false})

	var tube := _mat(Color("dfffe8"), 2.0)
	for y in [1, 5, 9, 12]:
		for x in [1, 5, 9, 13]:
			var p := Vector3(x * CELL, 4.45, y * CELL)
			_box(self, Vector3(1.4, 0.06, 0.18), p, tube)
			var lamp := OmniLight3D.new()
			lamp.position = p + Vector3(0, -0.4, 0)
			lamp.light_color = Color("d6ffe4")
			lamp.light_energy = 0.7
			lamp.omni_range = 8.5
			add_child(lamp)
			lamps.append(lamp)

func _add_monster(spot: Vector2, height: float) -> Monster:
	var m := Monster.new()
	m.game = self
	m.height = height
	m.position = Vector3(spot.x, 0, spot.y)
	add_child(m)
	m.voices = {
		"tho": sound.voice("tho", m, height * 0.8, -4.0),
		"ren": sound.voice("ren", m, height * 0.8, 1.0),
		"nang": sound.voice("nang", m, 0.2, 3.0),
		"di": 0.0,   # còn bao xa tới bước chân kế
	}
	m.voices.tho.play()
	monsters.append(m)
	if monsters.size() == 1:
		monster = m
	return m

func nearest_monster() -> Monster:
	return monsters.reduce(func(a, b): return a if a.at().distance_to(player_at()) < b.at().distance_to(player_at()) else b)

func _far_spot() -> Vector2:
	return free_cells.map(cell_pos).reduce(func(a, b): return a if a.distance_to(player_at()) > b.distance_to(player_at()) else b)

func _stock(parent: Node, p: Vector3, goods: Array, rng: RandomNumberGenerator) -> void:
	for level in [0.15, 0.75, 1.35]:
		for side in [Vector3(0, 0, 0.78), Vector3(0, 0, -0.78), Vector3(0.78, 0, 0), Vector3(-0.78, 0, 0)]:
			var along := Vector3(absf(side.z), 0, absf(side.x)).normalized()
			for k in [-0.55, 0.0, 0.55]:
				var tall := rng.randf_range(0.2, 0.45)
				_box(parent, Vector3(0.34, tall, 0.34), p + side + along * k + Vector3(0, level + 0.035 + tall / 2.0, 0), goods[rng.randi() % goods.size()])

func _player(p: Vector3) -> void:
	player = CharacterBody3D.new()
	var shape := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.7
	shape.shape = cap
	shape.position.y = 0.85
	player.add_child(shape)
	player.position = p
	camera = Camera3D.new()
	camera.position.y = 1.6
	camera.fov = 75.0
	player.add_child(camera)
	var torch := SpotLight3D.new()
	torch.light_energy = 2.2
	torch.spot_range = 14.0
	torch.spot_angle = 28.0
	camera.add_child(torch)
	face_light = OmniLight3D.new()
	face_light.light_color = Color("ff8a70")
	face_light.omni_range = 2.5
	face_light.position = Vector3(0, -0.35, -0.1)
	face_light.visible = false
	camera.add_child(face_light)
	add_child(player)

func _hud() -> void:
	var layer := CanvasLayer.new()
	add_child(layer)
	info = _label(layer, Vector2(20, 14), 26)
	banner = _label(layer, Vector2(0, 540), 30)
	banner.size.x = 1280
	banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _label(parent: Node, at: Vector2, font_size: int) -> Label:
	var l := Label.new()
	l.position = at
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", Color.BLACK)
	l.add_theme_constant_override("outline_size", 8)
	parent.add_child(l)
	return l

func say(text: String, seconds: float) -> void:
	if text.begins_with("Loa:"):
		sound.play("loa")
	banner.text = text
	banner_time = seconds

func player_at() -> Vector2:
	return Vector2(player.position.x, player.position.z)

func clear_line(a: Vector2, b: Vector2) -> bool:
	var n := int(a.distance_to(b) / 0.4) + 1
	for i in n + 1:
		var c := to_cell(a.lerp(b, float(i) / n))
		if grid.region.has_point(c) and grid.is_point_solid(c):
			return false
	return true

# đường đi theo tâm ô, bỏ ô đang đứng
func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	var a := to_cell(from)
	var b := to_cell(to)
	if grid.is_point_solid(a) or grid.is_point_solid(b):
		return PackedVector2Array()
	var out := PackedVector2Array()
	for c in grid.get_id_path(a, b):
		out.append(cell_pos(c))
	if out.size() > 1 and from.distance_to(out[1]) <= out[0].distance_to(out[1]) + 0.01:
		out.remove_at(0)
	if out.size() > 0 and a == b:
		out[0] = to
	return out

func random_spot() -> Vector2:
	return cell_pos(free_cells.pick_random())

func heard() -> void:
	sound.play("hm")
	say("Khách: '...hửm?'", 1.5)

func make_noise(radius: float) -> void:
	noise = maxf(noise, radius / NOISE_STOCK)
	for m in monsters:
		m.hear(player_at(), radius)

func spotted() -> void:
	sound.play("rit")
	say("Khách: 'EM ƠI... CHỖ NÀY BÁN GÌ?'", 2.5)

func near_shelf() -> int:
	for i in shelves.size():
		if not shelves[i].done and player_at().distance_to(shelves[i].pos) < CELL * 1.25:
			return i
	return -1

func restock(i: int, delta: float) -> void:
	var s: Dictionary = shelves[i]
	s.progress += delta / 2.5
	if s.progress >= 1.0:
		s.done = true
		s.stock.visible = true
		s.tag.visible = false
		done += 1
		sound.play("xep")
		say(LINES[(done - 1) % LINES.size()], 4.0)
		if done == 2 or done == 5:
			scare_in = 1.3
		if done == shelves.size():
			_end("thang", "Hết ca. Trời sáng rồi.\nQuản lý: 'Em làm tốt lắm. Mai lại nhé?'   R: làm lại")

func _end(result: String, text: String) -> void:
	state = result
	say(text, 999.0)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _lights(on: bool) -> void:
	for lamp in lamps:
		lamp.visible = on
	environment.ambient_light_energy = 0.32 if on else 0.02

# "truoc": tắt đèn rồi mặt nó ngay trước mũi. "sau": giật mình quay lại, nó đứng sau lưng.
func start_scare(kind: String) -> void:
	scare = kind
	scare_t = 0.0
	scares += 1
	banner_time = 0.0
	banner.visible = false
	player.velocity = Vector3.ZERO
	scare_yaw = player.rotation.y
	if kind == "chet":
		state = "chet"
		_show_face()
	else:
		monster = nearest_monster()
		_lights(false)
		sound.play("tat")
		monster.visible = false

# dí mặt quái vào sát máy quay
func _show_face() -> void:
	var forward := -player.global_basis.z
	camera.rotation.x = 0.0
	for m in monsters:
		m.visible = m == monster
	monster.body.get_skeleton().advance(0.0)   # vẽ lại tư thế hù ngay
	monster.face = monster.live_face()
	monster.rotation = Vector3(0, atan2(-forward.x, -forward.z), 0)
	monster.position = camera.global_position + forward * 1.3 - monster.basis * monster.face + Vector3.UP * FACE_UP
	face_light.visible = true
	face_light.light_energy = 0.55
	sound.play("hu")

func _scare_step(delta: float) -> void:
	var before := scare_t
	scare_t += delta
	var wait := 0.0 if scare == "chet" else 1.4
	if scare == "sau":
		# im lặng, rồi đầu tự quay ra sau
		player.rotation.y = scare_yaw + PI * smoothstep(0.7, 1.3, scare_t)
	if before < wait and scare_t >= wait:
		_show_face()
	if scare_t < wait:
		return
	var t := scare_t - wait
	# lao tới và rung
	var forward := -player.global_basis.z
	var reach := lerpf(1.3, 0.85, smoothstep(0.0, 0.25, t))
	var shake := Vector3(randf_range(-1, 1), randf_range(-1, 1), 0) * 0.035 * maxf(0.0, 1.0 - t)
	monster.body.scare_tick(delta)
	monster.face = monster.live_face()
	monster.position = camera.global_position + forward * reach - monster.basis * monster.face + player.basis * shake + Vector3.UP * FACE_UP
	camera.h_offset = shake.x * 0.6
	camera.v_offset = shake.y * 0.6
	face_light.light_energy = 0.55 if int(t * 18.0) % 3 != 0 else 0.15
	if t < 0.9:
		return
	camera.h_offset = 0.0
	camera.v_offset = 0.0
	face_light.visible = false
	if scare == "chet":
		monster.visible = false
		_lights(false)
		_end("chet", "Khách đã tìm được thứ cần mua.\nLà bạn.   R: làm lại")
	else:
		_lights(true)
		for m in monsters:
			m.visible = true
			if m == monster or m.at().distance_to(player_at()) < 8.0:
				_send_away(m)
		say("Loa: 'Xin lỗi quý khách vì sự cố điện.'", 3.0)
	scare = ""

func _send_away(m: Monster) -> void:
	var far := _far_spot()
	m.position = Vector3(far.x, 0, far.y)
	m.reset_mind()
	m.rest = 4.0

func _unhandled_input(e: InputEvent) -> void:
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		player.rotate_y(-e.relative.x * 0.0025)
		camera.rotation.x = clampf(camera.rotation.x - e.relative.y * 0.0025, -1.2, 1.2)
	elif e is InputEventKey and e.pressed and e.keycode == KEY_ESCAPE:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	elif e is InputEventMouseButton and e.pressed and state == "choi":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _physics_process(delta: float) -> void:
	banner_time -= delta
	banner.visible = banner_time > 0.0
	if Input.is_action_just_pressed("lai"):
		get_tree().reload_current_scene()
		return
	if scare != "":
		_scare_step(delta)
		return
	if state != "choi":
		return
	if scare_in > 0.0:
		scare_in -= delta
		if scare_in <= 0.0:
			start_scare("truoc" if done < 5 else "sau")
			return
	player.rotate_y(Input.get_axis("xoay_phai", "xoay_trai") * 2.0 * delta)
	var move := Input.get_vector("trai", "phai", "len", "xuong") + bot_move
	var quiet := Input.is_action_pressed("ron_ren") or bot_sneak
	var v := player.basis * Vector3(move.x, 0, move.y) * (SNEAK if quiet else WALK)
	camera.position.y = move_toward(camera.position.y, 1.3 if quiet else 1.6, delta * 2.0)
	player.velocity = Vector3(v.x, 0, v.z)
	player.move_and_slide()

	step_left -= v.length() * delta
	if step_left <= 0.0 and v.length() > 0.1:
		step_left = 0.8
		if not quiet:
			sound.play("buoc")
			make_noise(NOISE_STEP)

	var i := near_shelf()
	if i >= 0 and Input.is_action_pressed("xep"):
		restock(i, delta * (0.5 if quiet else 1.0))
		clatter -= delta
		if clatter <= 0.0:
			clatter = 0.6
			if not quiet:
				sound.play("do")
			make_noise(NOISE_QUIET_STOCK if quiet else NOISE_STOCK)
	noise = move_toward(noise, 0.0, delta * 0.9)
	groan_in -= delta
	var groaner := -1
	if groan_in <= 0.0:
		groan_in = randf_range(3.0, 7.0)
		groaner = randi() % monsters.size()
	for k in monsters.size():
		var m: Monster = monsters[k]
		var was := m.position
		m.step(delta)
		m.voices.di -= was.distance_to(m.position)
		if m.voices.di <= 0.0:
			m.voices.di = 1.1
			m.voices.nang.pitch_scale = randf_range(0.85, 1.1)
			m.voices.nang.play()
		if k == groaner:
			m.voices.ren.pitch_scale = randf_range(0.8, 1.15)
			m.voices.ren.play()
		m.voices.tho.pitch_scale = 1.7 if m.chasing else 1.0
	clank_in -= delta
	if clank_in <= 0.0:
		clank_in = randf_range(8.0, 18.0)
		sound.sounds["xa"].pitch_scale = randf_range(0.6, 1.4)
		sound.play("xa")

	var close := nearest_monster()
	var gap := close.at().distance_to(player_at())
	beat -= delta
	if gap < 10.0 and beat <= 0.0:
		beat = clampf(gap / 9.0, 0.35, 1.1)
		sound.play("tim")
	if state == "choi" and gap < 0.9:
		monster = close
		start_scare("chet")

	info.text = "Kệ đã xếp: %d/%d" % [done, shelves.size()]
	info.text += "\nTiếng ồn " + "█".repeat(ceili(noise * 10.0))
	var modes: Array = monsters.map(func(m): return m.mode)
	if "duoi" in modes:
		info.text += "\nCHẠY!"
	elif "nghe" in modes:
		info.text += "\nCó đứa nghe thấy gì đó..."
	elif "tim" in modes:
		info.text += "\nTụi nó đang lục tìm"
	if i >= 0:
		info.text += "\nGiữ E để xếp hàng  %d%%" % int(shelves[i].progress * 100.0)
