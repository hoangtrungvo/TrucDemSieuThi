extends Node3D
# Người khách cao: đi tuần, thấy thì đuổi, mất dấu thì tới chỗ thấy lần cuối.

const BodyAnim := preload("res://scripts/body_anim.gd")
const WALK := 1.5
const RUN := 3.2         # người chơi đi 2.2: chạy không lại, phải đợi nó hụt hơi
const TIRED := 1.2
const BURST := 3.5       # chạy được từng này giây
const PANT := 2.5        # rồi thở dốc từng này giây
const SIGHT := 14.0

var game
var path: PackedVector2Array = []
var chasing := false
var last_seen := Vector2.INF
var mode := "tuan"       # tuan, nghe, duoi, tim
var heard_at := Vector2.ZERO
var to_search: Array = []
var sees_off := false     # cho bài test: bịt mắt
var rest := 0.0
var anim: AnimationPlayer
var brain: BTPlayer
var body: BodyAnim
var height := 3.6         # kệ cao 2 m, nên đầu nó nhô hẳn lên trên
var burst := 0.0
var voices := {}
var face := Vector3(0, 2.3, 0.3)   # chỗ cái mặt, để dí sát vào máy quay

func _ready() -> void:
	brain = BTPlayer.new()
	brain.agent_node = NodePath("..")
	brain.update_mode = BTPlayer.MANUAL   # game tự gọi, để lúc hù thì nó đứng yên
	add_child(brain)
	brain.owner = self
	# gán cây sau khi có owner, nếu không LimboAI không biết cảnh gốc
	brain.behavior_tree = load("res://ai/con_ma.tres")
	var model: Node3D = load("res://models/quai_cao.glb").instantiate()
	add_child(model)
	var players := model.find_children("*", "AnimationPlayer", true, false)
	if players.size() > 0:
		anim = players[0]
		var clip: String = anim.get_animation_list()[0]
		anim.get_animation(clip).loop_mode = Animation.LOOP_LINEAR
		anim.play(clip)
		anim.advance(0.0)
	# đo theo tư thế đang hiển thị, không theo khung lưới gốc
	var box := shown_box("*")
	var k := height / box.size.y
	model.scale = Vector3.ONE * k
	model.position = -Vector3(box.get_center().x, box.position.y, box.get_center().z) * k
	face = shown_box("ojo*").get_center()
	var sk: Skeleton3D = model.find_children("*", "Skeleton3D", true, false)[0]
	body = BodyAnim.new()
	var eye_in_bones := sk.to_local(to_global(face))
	body.eyes_on_head = sk.get_bone_global_pose(sk.find_bone(BodyAnim.HEAD)).affine_inverse() * eye_in_bones
	body.eyes = eye_in_bones
	sk.add_child(body)
	var to_bones := sk.global_basis.inverse()
	body.side = (to_bones * global_basis.x).normalized()
	body.up = (to_bones * global_basis.y).normalized()
	body.front = (to_bones * global_basis.z).normalized()

# Hộp bao của các lưới sau khi bộ xương đã uốn chúng, theo toạ độ của con quái.
func shown_box(pattern: String) -> AABB:
	var box := AABB()
	var first := true
	var to_me := global_transform.affine_inverse()
	for mi: MeshInstance3D in find_children(pattern, "MeshInstance3D", true, false):
		var sk := mi.get_node(mi.skeleton) as Skeleton3D
		var poses: Array[Transform3D] = []
		for i in mi.skin.get_bind_count():
			var bone := mi.skin.get_bind_bone(i)
			if bone < 0:
				bone = sk.find_bone(mi.skin.get_bind_name(i))
			poses.append(sk.get_bone_global_pose(bone) * mi.skin.get_bind_pose(i))
		for surface in mi.mesh.get_surface_count():
			var arrays := mi.mesh.surface_get_arrays(surface)
			var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var bones: PackedInt32Array = arrays[Mesh.ARRAY_BONES]
			var weights: PackedFloat32Array = arrays[Mesh.ARRAY_WEIGHTS]
			var per := bones.size() / verts.size()
			for v in verts.size():
				var p := Vector3.ZERO
				for j in per:
					var w := weights[v * per + j]
					if w > 0.0:
						p += (poses[bones[v * per + j]] * verts[v]) * w
				p = to_me * (sk.global_transform * p)
				if first:
					box = AABB(p, Vector3.ZERO)
					first = false
				else:
					box = box.expand(p)
	return box

# Mắt đang ở đâu trên hình, theo toạ độ của con quái.
func live_face() -> Vector3:
	return to_local(body.get_skeleton().to_global(body.eyes))

func at() -> Vector2:
	return Vector2(position.x, position.z)

func sees() -> bool:
	if sees_off:
		return false
	var target: Vector2 = game.player_at()
	var d := target - at()
	if d.length() > SIGHT:
		return false
	var facing := Vector2(sin(rotation.y), cos(rotation.y))
	if not chasing and d.length() > 2.5 and facing.dot(d.normalized()) < 0.3:
		return false
	return game.clear_line(at(), target)

# Tiếng động đi theo lối đi: kệ chắn thì phải vòng, nên xa hơn đường chim bay.
func hear(where: Vector2, radius: float) -> bool:
	if chasing or radius <= 0.0:
		return false
	var way: PackedVector2Array = game.route(at(), where)
	if way.is_empty() or way.size() * game.CELL > radius + game.CELL:
		return false
	if mode != "nghe":
		rest = 0.7          # khựng lại, quay đầu về phía tiếng động
		game.heard()
	mode = "nghe"
	heard_at = where
	path = way
	return true

func reset_mind() -> void:
	path = PackedVector2Array()
	chasing = false
	mode = "tuan"
	to_search.clear()

# Ra quyết định nằm ở cây hành vi ai/con_ma.tres. Dưới đây là "tay chân" cho cây gọi.
func step(delta: float) -> void:
	var before := position
	brain.update(delta)
	var moved := before.distance_to(position)
	body.blend(mode, moved, delta, mode == "duoi" and rest > 0.0)

func notice() -> void:
	if not chasing:
		chasing = true
		rest = 0.8          # rít lên đã rồi mới lao tới
		burst = 0.0
		game.spotted()
	mode = "duoi"
	last_seen = game.player_at()
	path = game.route(at(), last_seen)

# Đi một nhịp theo đường đang có. Trả về true khi đã hết đường.
func walk(delta: float) -> bool:
	if rest > 0.0:
		rest -= delta
		if mode == "nghe":
			_turn(heard_at - at(), delta)
		elif mode == "duoi":
			_turn(last_seen - at(), delta)
		return false
	if path.is_empty():
		return true
	var next := path[0]
	var d := next - at()
	var speed: float = {"tuan": WALK, "tim": WALK * 1.3, "nghe": WALK * 1.7, "duoi": RUN}[mode]
	if mode == "duoi":
		burst = fmod(burst + delta, BURST + PANT)
		if burst > BURST:
			speed = TIRED
	if d.length() <= speed * delta:
		position = Vector3(next.x, 0, next.y)
		path.remove_at(0)
	else:
		var v := d.normalized() * speed * delta
		position += Vector3(v.x, 0, v.y)
	_turn(d, delta)
	if anim:
		anim.speed_scale = speed / WALK * 2.0
	return false

func _turn(d: Vector2, delta: float) -> void:
	if d.length() > 0.01:
		rotation.y = lerp_angle(rotation.y, atan2(d.x, d.y), minf(1.0, delta * 6.0))

# mất dấu: chọn ba chỗ quanh đó để lục
func begin_search(centre: Vector2) -> void:
	var near: Array = game.free_cells.map(game.cell_pos).filter(func(p): return p.distance_to(centre) < 7.0 and p.distance_to(centre) > 1.0)
	near.shuffle()
	to_search = near.slice(0, 3)
	chasing = false
	mode = "tim"
	rest = 0.8
	path = PackedVector2Array()

# false = hết chỗ lục, quay lại đi tuần
func next_search() -> bool:
	if to_search.is_empty():
		mode = "tuan"
		rest = 1.0
		return false
	path = game.route(at(), to_search.pop_back())
	return true

func pick_patrol(near_chance: float) -> void:
	var spot: Vector2 = game.random_spot()
	if randf() < near_chance:
		var around: Array = game.free_cells.map(game.cell_pos).filter(func(p): return p.distance_to(game.player_at()) < 9.0 and p.distance_to(game.player_at()) > 3.0)
		if not around.is_empty():
			spot = around.pick_random()
	path = game.route(at(), spot)
