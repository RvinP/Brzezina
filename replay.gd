@abstract
extends SceneTree

@abstract func _run() -> void
@abstract func _expect(condition: bool, label: String) -> void

var game
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _event(code: int, down: bool) -> void:
	var input := InputEventKey.new()
	input.keycode = code
	input.physical_keycode = code
	input.pressed = down
	Input.parse_input_event(input)
	Input.flush_buffered_events()

func _press(code: int) -> void:
	_event(code, true)
	_event(code, false)

func _click() -> void:
	for down in [true, false]:
		var button := InputEventMouseButton.new()
		button.button_index = MOUSE_BUTTON_LEFT
		button.pressed = down
		Input.parse_input_event(button)
		Input.flush_buffered_events()

func _hold(seconds: float) -> void:
	for n in roundi(60 * seconds):
		await physics_frame

func _look(at: Vector3, seconds: float) -> void:
	var line: Vector3 = at - game.camera.global_position
	var yaw: float = game.player.rotation.y
	var tilt: float = game.pitch
	var steps := roundi(60 * seconds)
	for n in steps:
		var f := smoothstep(0.0, 1.0, (n + 1.0) / steps)
		var h := lerp_angle(yaw, atan2(-line.x, -line.z), f)
		var v := lerpf(tilt, asin(line.normalized().y), f)
		var mouse := InputEventMouseMotion.new()
		mouse.relative = Vector2(angle_difference(h,game.player.rotation.y), game.pitch - v) / 0.0025
		root.push_input(mouse, true)
		await physics_frame

func _go(x: float, z: float, run := false) -> void:
	var destination := Vector3(x, 1.62, z)
	await _look(destination, 0.52)
	_event(KEY_SHIFT, run)
	_event(KEY_W, true)
	for n in 180:
		var pos: Vector3 = game.player.position
		if Vector2(pos.x - x, pos.z - z).length() < 0.09:
			break
		await physics_frame
	_event(KEY_W, false)
	_event(KEY_SHIFT, false)
	await _hold(0.1)
	_expect(game.player.position.distance_to(Vector3(x,0,z)) < 0.22, "Trasa do " + str(destination))

