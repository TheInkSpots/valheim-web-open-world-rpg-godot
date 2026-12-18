extends Node
## ProceduralAudio Autoload: Lightweight synthesized audio engine for WebGL 2.0.
## Generates crisp Norse SFX (sword swing, wood chop, parry clang, bow release, boss horn,
## build snap, water splash, level-up chime) at zero asset download cost (< 0 KB).

const SAMPLE_RATE: int = 22050

var _sfx_cache: Dictionary = {} # StringName -> AudioStreamWAV
var _player_pool: Array[AudioStreamPlayer] = []
var _pool_index: int = 0
var _audio_unlocked: bool = false


func _ready() -> void:
	# Skip audio hardware init in headless CI runs
	if DisplayServer.get_name() == "headless":
		return
	for i: int in range(8):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		add_child(p)
		_player_pool.append(p)
	_pregenerate_sfx()


func unlock_audio() -> void:
	_audio_unlocked = true


func play_sfx(sfx_id: StringName, volume_db: float = -8.0, pitch_jitter: float = 0.08) -> void:
	if _player_pool.is_empty() or not _sfx_cache.has(sfx_id):
		return
	var player: AudioStreamPlayer = _player_pool[_pool_index]
	_pool_index = (_pool_index + 1) % _player_pool.size()
	player.stream = _sfx_cache[sfx_id]
	player.volume_db = volume_db
	player.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	player.play()


func play_sfx_3d(sfx_id: StringName, world_pos: Vector3, volume_db: float = -6.0) -> void:
	if DisplayServer.get_name() == "headless" or not _sfx_cache.has(sfx_id):
		return
	var p3d: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
	p3d.stream = _sfx_cache[sfx_id]
	p3d.volume_db = volume_db
	p3d.max_distance = 45.0
	p3d.pitch_scale = randf_range(0.92, 1.08)
	get_tree().current_scene.add_child(p3d)
	p3d.global_position = world_pos
	p3d.finished.connect(p3d.queue_free, CONNECT_ONE_SHOT)
	p3d.play()


func _pregenerate_sfx() -> void:
	_sfx_cache[&"swing"] = _make_noise_burst(0.14, 420.0, 140.0, 0.5)
	_sfx_cache[&"hit_flesh"] = _make_tone_sweep(0.12, 180.0, 70.0, 0.75, true)
	_sfx_cache[&"chop_wood"] = _make_tone_sweep(0.13, 240.0, 95.0, 0.85, true)
	_sfx_cache[&"mine_rock"] = _make_tone_sweep(0.16, 620.0, 290.0, 0.7, true)
	_sfx_cache[&"parry_clang"] = _make_chord_bell(0.45, [587.33, 880.0, 1318.5], 0.85)
	_sfx_cache[&"block_thud"] = _make_tone_sweep(0.14, 150.0, 65.0, 0.8, false)
	_sfx_cache[&"bow_shoot"] = _make_tone_sweep(0.18, 340.0, 120.0, 0.55, false)
	_sfx_cache[&"magic_cast"] = _make_chord_bell(0.32, [330.0, 495.0, 660.0], 0.6)
	_sfx_cache[&"build_place"] = _make_tone_sweep(0.11, 210.0, 135.0, 0.65, false)
	_sfx_cache[&"eat_food"] = _make_tone_sweep(0.18, 280.0, 390.0, 0.45, false)
	_sfx_cache[&"skill_up"] = _make_chord_bell(0.55, [440.0, 554.37, 659.25, 880.0], 0.55)
	_sfx_cache[&"boss_horn"] = _make_horn(0.95, 110.0, 0.85)
	_sfx_cache[&"forsaken_power"] = _make_chord_bell(0.75, [220.0, 329.63, 440.0, 659.25], 0.75)
	_sfx_cache[&"ui_click"] = _make_tone_sweep(0.05, 520.0, 420.0, 0.35, false)
	_sfx_cache[&"pickup"] = _make_tone_sweep(0.09, 440.0, 660.0, 0.45, false)


func _make_tone_sweep(duration: float, freq_start: float, freq_end: float, amp: float, add_noise: bool) -> AudioStreamWAV:
	var frames: int = maxi(64, int(duration * SAMPLE_RATE))
	var data: PackedByteArray = PackedByteArray()
	data.resize(frames * 2)
	var phase: float = 0.0
	for i: int in range(frames):
		var t: float = float(i) / float(frames)
		var freq: float = lerpf(freq_start, freq_end, t)
		phase += TAU * freq / float(SAMPLE_RATE)
		var env: float = pow(1.0 - t, 1.8)
		var sample: float = sin(phase) * 0.75
		if add_noise:
			sample += randf_range(-0.35, 0.35) * (1.0 - t)
		var s16: int = clampi(int(sample * env * amp * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, s16)
	return _wrap_wav(data)


func _make_noise_burst(duration: float, freq_a: float, freq_b: float, amp: float) -> AudioStreamWAV:
	var frames: int = maxi(64, int(duration * SAMPLE_RATE))
	var data: PackedByteArray = PackedByteArray()
	data.resize(frames * 2)
	var prev: float = 0.0
	for i: int in range(frames):
		var t: float = float(i) / float(frames)
		var env: float = sin(t * PI) * (1.0 - t * 0.5)
		var white: float = randf_range(-1.0, 1.0)
		var alpha: float = clampf(lerpf(freq_a, freq_b, t) / float(SAMPLE_RATE) * 6.0, 0.02, 0.9)
		prev = lerpf(prev, white, alpha)
		var s16: int = clampi(int(prev * env * amp * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, s16)
	return _wrap_wav(data)


func _make_chord_bell(duration: float, freqs: Array, amp: float) -> AudioStreamWAV:
	var frames: int = maxi(64, int(duration * SAMPLE_RATE))
	var data: PackedByteArray = PackedByteArray()
	data.resize(frames * 2)
	var inv_n: float = 1.0 / float(maxi(1, freqs.size()))
	for i: int in range(frames):
		var t: float = float(i) / float(frames)
		var sec: float = float(i) / float(SAMPLE_RATE)
		var env: float = exp(-t * 4.2)
		var sum: float = 0.0
		for f: Variant in freqs:
			sum += sin(TAU * float(f) * sec)
		var s16: int = clampi(int(sum * inv_n * env * amp * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, s16)
	return _wrap_wav(data)


func _make_horn(duration: float, base_freq: float, amp: float) -> AudioStreamWAV:
	var frames: int = maxi(64, int(duration * SAMPLE_RATE))
	var data: PackedByteArray = PackedByteArray()
	data.resize(frames * 2)
	for i: int in range(frames):
		var t: float = float(i) / float(frames)
		var sec: float = float(i) / float(SAMPLE_RATE)
		var env: float = minf(t * 6.0, 1.0) * pow(1.0 - t, 0.9)
		var s: float = (
			sin(TAU * base_freq * sec) * 0.55
			+ sin(TAU * base_freq * 2.0 * sec) * 0.25
			+ sin(TAU * base_freq * 3.0 * sec) * 0.15
		)
		var s16: int = clampi(int(s * env * amp * 32767.0), -32767, 32767)
		data.encode_s16(i * 2, s16)
	return _wrap_wav(data)


func _wrap_wav(pcm_data: PackedByteArray) -> AudioStreamWAV:
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm_data
	return wav
