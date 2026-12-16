extends Node

const RATE = 22050
static var _bank: Dictionary[String, AudioStreamWAV] = {}
static var _pitch_state: int
var _players: Dictionary[String, AudioStreamPlayer] = {}
var _rng = RandomNumberGenerator.new()

func _ready() -> void:
	_rng.seed = 1987
	if _bank.is_empty():
		for cue in ["flash", "slide", "load", "step", "crack", "door", "key", "hurt", "win", "loss", "near"]:
			_bank[cue] = _synthesize(cue)
		_pitch_state = _rng.state
	else:
		_rng.state = _pitch_state
	for cue in _bank:
		var player = AudioStreamPlayer.new()
		player.stream = _bank[cue]
		player.max_polyphony = 4
		add_child(player)
		_players[cue] = player

func play(cue: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	var player = _players[cue]
	if cue in ["step", "crack", "hurt", "near"]:
		player.pitch_scale = _rng.randf_range(0.9, 1.1)
	player.play()

func _tone(samples: PackedFloat32Array, delay: float, length: float, gain: float, start_hz: float, end_hz: float, attack: float = 0.002) -> void:
	var offset = roundi(delay * RATE)
	var count = roundi(length * RATE)
	var phase = 0.0
	var rise = 1.0 / (attack * RATE)
	for i in count:
		var tail = 1.0 - float(i) / count
		phase += TAU / RATE * lerpf(end_hz, start_hz, tail * tail)
		samples[offset + i] += gain * sin(phase) * minf(i * rise, 1.0) * tail * tail

func _noise(samples: PackedFloat32Array, delay: float, length: float, gain: float, low_hz: float, high_hz: float, attack: float = 0.002, flutter: float = 0.0) -> void:
	var offset = roundi(delay * RATE)
	var count = roundi(length * RATE)
	var low = 1.0 - exp(-TAU * low_hz / RATE)
	var high = 1.0 - exp(-TAU * high_hz / RATE)
	var slow = 0.0
	var fast = 0.0
	var rise = 1.0 / (attack * RATE)
	for i in count:
		var white = _rng.randf_range(-1.0, 1.0)
		slow += low * (white - slow)
		fast += high * (white - fast)
		var tail = 1.0 - float(i) / count
		var level = gain * minf(i * rise, 1.0) * tail * tail
		if flutter > 0.0:
			level *= 1.0 + 0.42 * sin(i * TAU / RATE * flutter * (1.0 + 0.15 * tail))
		samples[offset + i] += (fast - slow) * level

func _synthesize(cue: String) -> AudioStreamWAV:
	var data = PackedFloat32Array()
	match cue:
		"flash":
			data.resize(RATE / 2)
			_noise(data, 0, 0.085, 0.86, 900, 9200)
			_tone(data, 0, 0.09, 0.35, 930, 130)
			_noise(data, 0.048, 0.078, 0.63, 180, 4700)
			_tone(data, 0.049, 0.083, 0.24, 570, 270)
			_tone(data, 0.07, 0.42, 0.084, 1210, 4700, 0.045)
		"slide":
			data.resize(RATE / 2)
			for i in 4:
				_noise(data, i * 0.024, 0.046, 0.48, 350, 5200)
			_tone(data, 0, 0.14, 0.21, 340, 620)
			_tone(data, 0.093, 0.18, 0.38, 250, 85)
			_tone(data, 0.1, 0.39, 0.17, 1030, 997)
		"load":
			data.resize(RATE)
			_noise(data, 0, 0.13, 0.58, 510, 6400)
			_tone(data, 0, 0.1, 0.27, 530, 210)
			_noise(data, 0.16, 0.54, 0.49, 360, 2700, 0.12, 38)
			_tone(data, 0.14, 0.49, 0.13, 320, 910, 0.09)
			_noise(data, 0.59, 0.135, 0.7, 650, 5800)
			_tone(data, 0.59, 0.19, 0.4, 290, 90)
			_tone(data, 0.7, 0.19, 0.1, 1510, 1510)
		"step":
			data.resize(RATE / 3)
			_tone(data, 0, 0.15, 0.17, 113, 48, 0.009)
			_noise(data, 0, 0.18, 0.82, 45, 490, 0.008)
			_noise(data, 0.062, 0.21, 0.17, 470, 2400, 0.017)
		"crack":
			data.resize(RATE / 2)
			_noise(data, 0, 0.14, 0.73, 240, 6800)
			_tone(data, 0, 0.11, 0.23, 370, 77)
			for i in 6:
				var hz = _rng.randf_range(1700, 4800)
				_tone(data, 0.008 * i * i, 0.27, 0.13, hz, hz * 0.98)
		"door":
			data.resize(RATE)
			_noise(data, 0, 0.17, 0.7, 70, 1800)
			_tone(data, 0, 0.19, 0.33, 176, 67)
			_tone(data, 0.09, 0.8, 0.28, 410, 179, 0.12)
			_tone(data, 0.09, 0.84, 0.14, 815, 350, 0.08)
			_noise(data, 0.1, 0.81, 0.75, 120, 1150, 0.1, 23)
		"key":
			data.resize(RATE)
			_noise(data, 0, 0.095, 0.26, 1700, 7700)
			_tone(data, 0, 0.42, 0.2, 1319, 1319)
			_tone(data, 0.085, 0.72, 0.21, 1976, 1976)
			_tone(data, 0.087, 0.37, 0.055, 4960, 4960)
		"hurt":
			data.resize(RATE / 2)
			_noise(data, 0, 0.19, 0.9, 40, 1200)
			_tone(data, 0, 0.25, 0.49, 154, 43)
			_noise(data, 0.035, 0.44, 0.59, 410, 2100, 0.028, 89)
			_tone(data, 0.039, 0.33, 0.19, 214, 110, 0.032)
		"win":
			data.resize(2 * RATE)
			var at = 0.0
			for hz in [392, 493.88, 587.33, 880, 783.99]:
				_tone(data, at, 1.1, 0.18, hz, hz, 0.012)
				_tone(data, at, 0.72, 0.09, hz * 0.5, hz * 0.5, 0.02)
				at += 0.158
		"loss":
			data.resize(2 * RATE)
			_tone(data, 0, 1.87, 0.41, 154, 35, 0.06)
			_tone(data, 0, 1.94, 0.24, 231, 49, 0.11)
			_noise(data, 0, 1.9, 0.74, 80, 890, 0.14, 7)
		"near":
			data.resize(2 * RATE)
			_noise(data, 0, 0.76, 0.65, 490, 3300, 0.23, 31)
			_noise(data, 0.53, 1.35, 1.22, 130, 980, 0.19, 49)
			_noise(data, 0.6, 1.06, 0.42, 1500, 4600, 0.09, 52)
			_tone(data, 0.52, 1.14, 0.17, 104, 51, 0.21)
	assert(not data.is_empty())
	var bytes = PackedByteArray()
	bytes.resize(data.size() * 2)
	for i in data.size():
		bytes.encode_s16(2 * i, roundi(clampf(data[i], -1, 1) * 32767))
	var stream = AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	return stream
