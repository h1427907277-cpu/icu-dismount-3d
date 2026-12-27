class_name AudioManager
extends Node

var _streams: Dictionary = {}
var _pool: Array[AudioStreamPlayer] = []
var _pool_idx: int = 0
var _ecg_timer: float = 0.0
var ecg_active: bool = true

func _ready() -> void:
	var names := [
		"thud_light",
		"bone_crack",
		"bone_shatter",
		"glass_shatter",
		"ecg_beep",
		"icu_arrive",
		"launch_whoosh",
		"sign_clang",
		"cannon_boom",
		"fan_whoosh",
		"water_splash",
		"car_honk",
		"pendulum_hit",
		"ped_yell",
		"boing_pad",
		"boom_barrel",
		"grip_snap",
		"bow_twang",
		"cat_meow",
		"tv_crash",
		"firework_whistle",
		"firework_boom",
		"manhole_splash",
		"truck_horn",
	]
	for n in names:
		var mp3_path := "res://assets/sfx/%s.mp3" % n
		var wav_path := "res://assets/sfx/%s.wav" % n
		if ResourceLoader.exists(mp3_path):
			_streams[n] = load(mp3_path)
		elif ResourceLoader.exists(wav_path):
			_streams[n] = load(wav_path)
	for i in range(10):
		var p := AudioStreamPlayer.new()
		p.bus = "Master"
		add_child(p)
		_pool.append(p)

func _process(delta: float) -> void:
	if ecg_active:
		_ecg_timer += delta
		if _ecg_timer >= 0.92:
			_ecg_timer = 0.0
			play_sfx("ecg_beep", -14.0, 1.0)

func play_sfx(name: String, volume_db: float = -4.0, pitch: float = 1.0) -> void:
	if not _streams.has(name) or _pool.is_empty():
		return
	var p := _pool[_pool_idx]
	_pool_idx = (_pool_idx + 1) % _pool.size()
	p.stream = _streams[name]
	p.volume_db = volume_db
	p.pitch_scale = clampf(pitch, 0.55, 1.65)
	p.play()
