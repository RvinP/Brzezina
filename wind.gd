extends Node

const RATE := 11025
const LENGTH := 20.0
static var _wind: AudioStreamWAV
var _player := AudioStreamPlayer.new()

func _ready() -> void:
	if not _wind:
		_wind = _soundscape()
	_player.stream = _wind
	add_child(_player)
	if DisplayServer.get_name() != "headless":
		_player.play()

func set_paused(paused: bool) -> void:
	_player.stream_paused = paused

func _soundscape() -> AudioStreamWAV:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1816
	var count := roundi(RATE * LENGTH)
	var bytes := PackedByteArray()
	bytes.resize(count * 2)
	var rumble := 0.0
	var air := 0.0
	for i in count:
		var t := float(i) / RATE
		var cycle := TAU * t / LENGTH
		var gust := 0.56 + 0.28 * sin(cycle * 3.0) + 0.15 * sin(cycle * 7.0 + 1.2)
		var noise := rng.randf_range(-1.0, 1.0)
		rumble += 0.058 * (noise - rumble)
		air += 0.35 * (noise - air)
		var wind := rumble * 0.32 + (air - rumble) * 0.085 * gust
		wind *= gust * smoothstep(0.0, 0.8, minf(t, LENGTH - t))
		var drone := 0.031 * sin(TAU * t * 73.4) + 0.018 * sin(TAU * t * 110.0 + sin(cycle))
		drone += 0.016 * gust * sin(TAU * t * 174.6 + 2.4 * sin(cycle * 5.0))
		var bell := 0.0
		var age := t - 5.5
		if age > 0.0:
			var phase := TAU * age
			bell = 0.043 * sin(phase * 146.8) + 0.026 * sin(phase * 147.45)
			bell += (0.023 * sin(phase * 351.7) + 0.017 * sin(phase * 594.2)) * exp(-age)
			bell *= smoothstep(0.0, 0.075, age) * exp(-0.53 * age)
		bytes.encode_s16(2 * i, roundi((wind + drone + bell) * 32767))
	var stream := AudioStreamWAV.new()
	stream.format = AudioStreamWAV.FORMAT_16_BITS
	stream.mix_rate = RATE
	stream.data = bytes
	stream.loop_end = count
	stream.loop_mode = AudioStreamWAV.LOOP_FORWARD
	return stream
