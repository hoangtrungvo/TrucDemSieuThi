extends Node
# Âm thanh tổng hợp: đèn rè, bước chân, tim đập, tiếng rít khi bị thấy.

const RATE := 22050
var sounds := {}

func _ready() -> void:
	sounds = {
		"re": _player(_make(2.0, func(t, _u): return sin(TAU * 100.0 * t) * 0.05 + sin(TAU * 200.0 * t) * 0.02 + randf_range(-0.008, 0.008)), true, -6.0),
		"buoc": _player(_make(0.12, func(t, u): return sin(TAU * 70.0 * t) * (1.0 - u) * 0.6 + randf_range(-0.2, 0.2) * pow(1.0 - u, 4.0)), false, -8.0),
		"tim": _player(_make(0.3, func(t, _u): return sin(TAU * 52.0 * t) * (exp(-30.0 * t) + 0.7 * exp(-30.0 * absf(t - 0.16)))), false, 0.0),
		"rit": _player(_make(1.3, func(t, u): return (fmod(t * (700.0 + 500.0 * u + 40.0 * sin(t * 60.0)), 1.0) - 0.5) * sin(PI * u) * 0.6), false, -6.0),
		"xep": _player(_make(0.25, func(t, u): return sin(TAU * (500.0 + 500.0 * u) * t) * (1.0 - u) * 0.4), false, -6.0),
		"hu": _player(_make(1.1, func(t, u): return clampf((fmod(t * (1100.0 - 500.0 * u + 90.0 * sin(t * 140.0)), 1.0) - 0.5) * 1.1 + randf_range(-0.5, 0.5) * (1.0 - u) + sin(TAU * 48.0 * t) * exp(-5.0 * t), -0.9, 0.9) * (1.0 - u * u)), false, -2.0),
		"tat": _player(_make(0.35, func(t, u): return (sin(TAU * 60.0 * t) * 0.5 + randf_range(-0.6, 0.6) * pow(1.0 - u, 8.0)) * (1.0 - u)), false, -4.0),
		"hm": _player(_make(0.9, func(t, u): return (sin(TAU * (95.0 + 60.0 * u) * t) + 0.5 * sin(TAU * (142.0 + 90.0 * u) * t)) * 0.3 * sin(PI * u) * (0.6 + 0.4 * sin(t * 70.0))), false, -3.0),
		"chan": _player(_make(0.25, func(t, u): return sin(TAU * 45.0 * t) * pow(1.0 - u, 2.0) * 0.8 + randf_range(-0.15, 0.15) * pow(1.0 - u, 6.0)), false, -6.0),
		"do": _player(_make(0.18, func(_t, u): return randf_range(-0.5, 0.5) * pow(1.0 - u, 3.0)), false, -10.0),
		# tiếng phát ra từ chính con quái (đặt trong không gian 3D)
		"tho": _player(_make(3.2, func(t, u): return randf_range(-1.0, 1.0) * 0.22 * (pow(maxf(0.0, sin(TAU * u)), 2.0) + 0.6 * pow(maxf(0.0, -sin(TAU * u)), 4.0)) + sin(TAU * 62.0 * t) * 0.12 * maxf(0.0, -sin(TAU * u))), true, 0.0),
		"ren": _player(_make(2.2, func(t, u): return (fmod(t * (88.0 - 30.0 * u + 7.0 * sin(t * 9.0)), 1.0) - 0.5) * 0.7 * sin(PI * u) * (0.7 + 0.3 * sin(t * 31.0))), false, 0.0),
		"nang": _player(_make(0.4, func(t, u): return sin(TAU * (58.0 - 26.0 * u) * t) * pow(1.0 - u, 2.0) * 0.95 + randf_range(-0.3, 0.3) * pow(1.0 - u, 9.0)), false, 0.0),
		# nền siêu thị
		"loa": _player(_make(1.2, func(t, _u): return (sin(TAU * 660.0 * t) * exp(-5.0 * t) + (sin(TAU * 523.0 * (t - 0.45)) * exp(-4.0 * (t - 0.45)) if t > 0.45 else 0.0)) * 0.3), false, -8.0),
		"xa": _player(_make(1.6, func(t, _u): return (sin(TAU * 310.0 * t) + sin(TAU * 473.0 * t) + sin(TAU * 797.0 * t)) * 0.12 * exp(-4.0 * t) + randf_range(-0.4, 0.4) * exp(-25.0 * t)), false, -14.0),
	}
	sounds["re"].play()

func play(sound: String) -> void:
	sounds[sound].play()

# Lấy tiếng ra khỏi loa 2D, gắn vào một vật trong cảnh để nghe được hướng và xa gần.
func voice(sound: String, on: Node3D, height: float, db: float) -> AudioStreamPlayer3D:
	var p := AudioStreamPlayer3D.new()
	p.stream = sounds[sound].stream
	p.position.y = height
	p.volume_db = db
	p.unit_size = 5.0
	p.max_distance = 30.0
	on.add_child(p)
	return p

func play_at(sound: String, db: float) -> void:
	sounds[sound].volume_db = db
	sounds[sound].play()

func _make(seconds: float, wave: Callable) -> AudioStreamWAV:
	var n := int(seconds * RATE)
	var bytes := PackedByteArray()
	bytes.resize(n * 2)
	for i in n:
		bytes.encode_s16(i * 2, int(clampf(wave.call(float(i) / RATE, float(i) / n), -1.0, 1.0) * 32000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = RATE
	w.data = bytes
	return w

func _player(stream: AudioStreamWAV, loop: bool, db: float) -> AudioStreamPlayer:
	if loop:
		stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
		stream.loop_end = stream.data.size() / 2
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = db
	add_child(p)
	return p
