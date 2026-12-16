extends Node3D

const Sound = preload("res://sound.gd")
const EVADE_SPEED := 20.0
const EVADE_DURATION := 0.15
const EVADE_COOLDOWN := 1.5

var player := CharacterBody3D.new()
var camera := Camera3D.new()
var gear
var sound := Sound.new()
var hud
var state := "play"
var life := 100
var elapsed := 0.0
var slot := 0
var swing := 0.0
var pitch := 0.0
var step_phase := 0.0
var jump_held := false
var jump_buffer := 0.0
var evade_queued := false
var evade_direction := Vector3.ZERO
var evade_wait := 0.0
var attacking := false
var click_slot := -1
var hurt := 0.0
var hit_time := 0.0
var message := ""
var message_time := 0.0

func _spawn(start: Vector3) -> void:
	player.collision_layer = 4
	player.collision_mask = 1
	player.position = start
	var collider := CollisionShape3D.new()
	var capsule := CapsuleShape3D.new()
	capsule.radius = 0.29
	capsule.height = 1.8
	collider.shape = capsule
	collider.position.y = 0.9
	player.add_child(collider)
	camera.position.y = 1.62
	camera.near = 0.03
	camera.fov = 77
	camera.add_child(gear)
	player.add_child(camera)
	add_child(player)

func _set_state(next: String) -> void:
	state = next
	click_slot = -1
	attacking = false
	jump_held = false
	jump_buffer = 0
	evade_queued = false
	for emitter in sound.get_children():
		emitter.stream_paused = state == "pause"
	if DisplayServer.get_name() != "headless" and not OS.get_cmdline_user_args().has("--shots"):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if state == "play" else Input.MOUSE_MODE_VISIBLE
	hud.queue_redraw()

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT and state == "play" and is_node_ready() and not OS.get_cmdline_user_args().has("--shots"):
		_set_state("pause")

func _unhandled_input(event: InputEvent) -> void:
	if state == "play":
		if event is InputEventMouseMotion:
			player.rotate_y(-event.relative.x * 0.0025)
			pitch = clampf(pitch - event.relative.y * 0.0025, -1.32, 1.32)
			camera.rotation.x = pitch
		elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
			attacking = event.pressed
			if attacking:
				click_slot = slot
	if not event is InputEventKey or event.echo:
		return
	var key: int = event.keycode
	if state == "play" and key == KEY_SPACE:
		jump_held = event.pressed
		if jump_held:
			jump_buffer = 0.12
	if not event.pressed:
		return
	if key == KEY_ESCAPE and state in ["play", "pause"]:
		_set_state("pause" if state == "play" else "play")
	elif key == KEY_M and state != "play":
		_menu()
	elif key == KEY_ENTER and state in ["won", "lost"]:
		_restart()
	elif state == "play" and event.physical_keycode == KEY_Q and is_zero_approx(evade_wait):
		evade_direction = _direction()
		if evade_direction == Vector3.ZERO:
			evade_direction = -player.basis.z
		evade_queued = true

func _restart() -> void:
	get_tree().reload_current_scene()

func _menu() -> void:
	get_tree().reload_current_scene()

func _direction() -> Vector3:
	var x := int(Input.is_physical_key_pressed(KEY_D)) - int(Input.is_physical_key_pressed(KEY_A))
	var z := int(Input.is_physical_key_pressed(KEY_S)) - int(Input.is_physical_key_pressed(KEY_W))
	return player.basis * Vector3(x,0,z).normalized()

func _move(delta: float) -> void:
	var direction := _direction()
	var speed := 10.2 if Input.is_key_pressed(KEY_SHIFT) else 6.4
	var ground := player.is_on_floor() or (elapsed == 0 and player.position.y <= 0)
	var jump := ground and (jump_held or jump_buffer > 0)
	var motion := Vector3(player.velocity.x,0,player.velocity.z)
	if ground and not jump:
		motion = direction * speed
	elif direction != Vector3.ZERO:
		var length := motion.length()
		if length == 0:
			motion = direction * (speed if ground else minf(speed,delta*28))
		else:
			var turn := motion.signed_angle_to(direction,Vector3.UP)
			var heading := motion.normalized().rotated(Vector3.UP,clampf(turn,-8*delta,8*delta))
			motion = heading * minf(maxf(length,speed*1.27),length+delta*23)
	jump_buffer = maxf(0,jump_buffer-delta)
	if jump:
		jump_buffer = 0
		sound.play("step")
	if evade_queued:
		evade_wait = EVADE_COOLDOWN
		evade_queued = false
	var remaining := evade_wait - (EVADE_COOLDOWN - EVADE_DURATION)
	var velocity := motion
	if remaining > 0:
		velocity = motion.lerp(evade_direction * EVADE_SPEED, minf(1,remaining/delta))
	velocity.y = 7.1 if jump else player.velocity.y - delta*24
	player.velocity = velocity
	player.move_and_slide()
	if remaining > 0:
		player.velocity.x = motion.x
		player.velocity.z = motion.z
	evade_wait = maxf(0,evade_wait-delta)
	if player.is_on_floor():
		var stride := floori(step_phase / PI)
		step_phase += player.get_real_velocity().length()*delta*1.78
		if not ground or floori(step_phase / PI) != stride:
			sound.play("step")
	camera.position.y = 1.62 + sin(2*step_phase)*0.012

func _hurt(amount: int) -> void:
	if state != "play" or hurt > 0:
		return
	hurt = 0.65
	life = maxi(0,life-amount)
	if life == 0:
		_set_state("lost")
		sound.play("loss")
	else:
		sound.play("hurt")

func _notice(text: String) -> void:
	message = text
	message_time = 1.1
