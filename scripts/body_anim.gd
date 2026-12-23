extends SkeletonModifier3D
# Hoạt ảnh bằng code, chồng lên động tác có sẵn trong file model.
# Góc dương quanh trục ngang: thân đổ về trước, tay chân đang buông thì đưa ra sau.

# tên xương trong file model
const SPINE := "Bone.001"
const NECK := "Bone.010"
const HEAD := "Bone.011"
const ARMS := [["Bone.003", "Bone.005", 0.0], ["Bone.007", "Bone.008", PI]]   # bắp tay, cẳng tay, lệch nhịp
const LEGS := [["Bone.013", "Bone.014", 0.0], ["Bone.018", "Bone.019", PI]]   # đùi, ống chân, lệch nhịp

var phase := 0.0       # nhịp bước, tăng theo quãng đường
var walking := 0.0     # 0 = đứng yên
var running := 0.0     # 1 = đang chạy dí
var time := 0.0
var hunch := 0.0       # lom khom
var reach := 0.0       # vươn tay ra chộp
var listen := 0.0      # nghiêng đầu nghe
var search := 0.0      # quay đầu dòm quanh
# các trục, theo toạ độ bộ xương
var side := Vector3.RIGHT
var up := Vector3.UP
var front := Vector3.BACK
# chỗ đôi mắt: gắn theo xương đầu, ghi lại đúng tư thế vừa vẽ
var eyes_on_head := Vector3.ZERO
var eyes := Vector3.ZERO     # theo toạ độ bộ xương

var scream := 0.0      # gào trước khi lao tới
var lift := 0.0        # hất mặt lên, chỉ dùng lúc hù
var twitch := Vector2.ZERO   # đầu giật cục: x = nghiêng, y = vặn
var twitch_to := Vector2.ZERO
var twitch_in := 1.0

# đổi nhanh sang tư thế của trạng thái hiện tại
func blend(mode: String, moved: float, delta: float, screaming := false) -> void:
	_tick(delta)
	lift = 0.0
	running = move_toward(running, 1.0 if moved > delta * 2.5 else 0.0, delta * 9.0)
	phase += moved * lerpf(3.6, 2.9, running)
	walking = move_toward(walking, 1.0 if moved > 0.001 else 0.0, delta * 9.0)
	scream = move_toward(scream, 1.0 if screaming else 0.0, delta * 8.0)
	hunch = move_toward(hunch, {"tuan": 0.15, "nghe": 0.3, "tim": 0.5, "duoi": 0.6}[mode], delta * 3.0)
	reach = move_toward(reach, 1.0 if mode == "duoi" and not screaming else 0.0, delta * 7.0)
	listen = move_toward(listen, 1.0 if mode == "nghe" else 0.0, delta * 8.0)
	search = move_toward(search, 1.0 if mode == "tim" else 0.0, delta * 5.0)

# Đầu đứng yên rồi bẻ phắt sang tư thế khác.
func _tick(delta: float) -> void:
	time += delta
	twitch_in -= delta
	if twitch_in <= 0.0:
		twitch_in = randf_range(0.12, 0.3) if running > 0.5 or scream > 0.5 else randf_range(0.5, 1.8)
		twitch_to = Vector2(randf_range(-0.6, 0.6), randf_range(-0.5, 0.5))
	twitch = twitch.move_toward(twitch_to, delta * 14.0)

# Cú hù: giơ tay chộp, đầu giật. Lưng để thẳng cho cái mặt ngang tầm mắt.
func pose_scare() -> void:
	hunch = 0.0
	listen = 0.0
	search = 0.0
	walking = 0.0
	running = 0.0
	scream = 0.0
	reach = 1.3
	lift = 0.55

func scare_tick(delta: float) -> void:
	running = 1.0       # cho đầu giật dồn dập
	_tick(delta)
	running = 0.0

func _process_modification() -> void:
	var sk := get_skeleton()
	var breathe := sin(time * 3.0) * 0.05
	var shiver := sin(time * 38.0) * scream
	_turn(sk, SPINE, side, hunch + breathe + 0.4 * running - 0.85 * scream + shiver * 0.07 + absf(sin(phase)) * lerpf(0.12, 0.28, running) * walking)
	_turn(sk, SPINE, front, sin(phase) * lerpf(0.14, 0.2, running) * walking)
	# cổ ngẩng ngược lại để mặt vẫn nhìn tới trước; gào thì ngửa hẳn
	_turn(sk, NECK, side, -hunch * 0.8 - 0.3 * running - 0.35 * scream - lift)
	_turn(sk, HEAD, front, 0.7 * listen + twitch.x + shiver * 0.25)
	_turn(sk, HEAD, up, twitch.y * (1.0 - search) + sin(time * 4.5) * 1.1 * search)
	for arm in ARMS:
		var p: float = phase + arm[2]
		var out := 1.0 if arm[2] == 0.0 else -1.0
		_turn(sk, arm[0], side, -sin(p) * 0.6 * walking * (1.0 - reach) - 1.3 * reach + sin(time * 19.0 + arm[2]) * 0.18 * reach - sin(p) * 1.2 * running + 0.5 * scream)
		_turn(sk, arm[0], front, out * (1.1 * scream + shiver * 0.15))
		_turn(sk, arm[1], side, -0.45 * reach - maxf(0.0, sin(p)) * 0.55 * walking - 0.8 * running - 0.6 * scream + shiver * 0.2)
	var stride := 0.6 + 0.2 * reach + 0.35 * running
	for leg in LEGS:
		var p: float = phase + leg[2]
		_turn(sk, leg[0], side, sin(p) * stride * walking - 0.25 * scream)
		_turn(sk, leg[1], side, maxf(0.0, -cos(p)) * lerpf(1.2, 1.9, running) * walking + 0.45 * scream)

func _turn(sk: Skeleton3D, bone_name: String, axis: Vector3, angle: float) -> void:
	var i := sk.find_bone(bone_name)
	if i < 0:
		return
	var parent := sk.get_bone_parent(i)
	var basis := sk.get_bone_global_pose(parent).basis.orthonormalized() if parent >= 0 else Basis.IDENTITY
	sk.set_bone_pose_rotation(i, Quaternion((basis.inverse() * axis).normalized(), angle) * sk.get_bone_pose_rotation(i))
