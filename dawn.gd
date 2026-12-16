extends "res://runner.gd"

const Village = preload("res://village.gd")
const Gear = preload("res://dawn_gear.gd")
const Curse = preload("res://malediction.gd")
const House = preload("res://bloodlines.gd")
const GRACE := 12.0
const Arsenal = preload("res://arsenal.gd")
const HOTKEYS := [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0, KEY_MINUS, KEY_EQUAL]

var village := Village.new()
var horde := preload("res://dawn_horde.gd").new()
var breached := false

var sky := preload("res://red_dawn.gd").new()
var wind := preload("res://wind.gd").new()
var pack := preload("res://vampire_pack.gd").new()
var drops := preload("res://dawn_drops.gd").new()
var landed := false
var book_open := false
var retry := false
var next_use: Array[float] = []

func _ready() -> void:
	add_child(village)
	add_child(preload("res://standards.gd").new())
	add_child(sky)
	add_child(wind)
	add_child(sound)
	gear = Gear.new()
	_spawn(Vector3(0,3.8,23))
	player.rotation.y = 0.32
	camera.fov = 58
	gear.hide()
	next_use.resize(Arsenal.ITEMS.size())
	add_child(drops)
	drops.setup(gear)
	add_child(pack)
	pack.setup(village)
	pack.damage.connect(_hurt)
	pack.slain.connect(_slain)
	add_child(horde)
	horde.prepare_hunt(pack.routes)
	horde.damage.connect(_bitten)
	pack.horde = horde
	var layer := CanvasLayer.new()
	add_child(layer)
	hud = preload("res://dawn_hud.gd").new()
	hud.game = self
	layer.add_child(hud)
	_set_state("title")
	if retry:
		_begin()
	if DisplayServer.get_name() != "headless":
		pack.warm_up_shaders()

func _begin() -> void:
	pack.end_circle()
	player.position = Village.START + Vector3.UP*17
	player.rotation.y = 0
	pitch = -0.44
	camera.rotation.x = pitch
	camera.fov = 77
	_set_state("play")
	sound.play("near")

func _set_state(next: String) -> void:
	super(next)
	wind.set_paused(state == "pause")

func _restart() -> void:
	var fresh = load("res://dawn.tscn").instantiate()
	fresh.retry = true
	get_tree().change_scene_to_node(fresh)

func _title(event: InputEvent) -> void:
	var key := 0
	if event is InputEventKey and event.pressed and not event.echo:
		key = event.keycode
	elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		key = KEY_ENTER
	if key == KEY_R or (book_open and key in [KEY_ENTER, KEY_ESCAPE]):
		book_open = not book_open
		hud.queue_redraw()
	elif not book_open:
		match key:
			KEY_ENTER: _begin()
			KEY_ESCAPE: get_tree().quit()

func _unhandled_input(event: InputEvent) -> void:
	if state == "title":
		_title(event)
		return
	if not landed and state == "play" and not (event is InputEventKey and event.keycode == KEY_ESCAPE):
		return
	super(event)
	if state != "play" or not event.is_pressed() or event.is_echo():
		return
	var choice := -1
	if event is InputEventKey:
		choice = HOTKEYS.find(event.physical_keycode if event.physical_keycode else event.keycode)
	elif event is InputEventMouseButton and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		var step := 1 if event.button_index == MOUSE_BUTTON_WHEEL_DOWN else -1
		for i in range(1, HOTKEYS.size()):
			var index := posmod(slot + step * i, HOTKEYS.size())
			if drops.levels[index] >= 0:
				choice = index
				break
	if choice < 0:
		return
	if drops.levels[choice] < 0:
		_notice("Znajdź: " + Arsenal.ITEMS[choice].title)
	else:
		slot = choice
		swing = 0.0

func _fall(delta: float) -> void:
	player.velocity.y -= delta*14
	player.move_and_slide()
	pitch = lerpf(-0.1,-0.44,clampf(player.position.y/17.0,0,1))
	camera.rotation.x = pitch
	if player.is_on_floor():
		landed = true
		sound.play("step")

func _physics_process(delta: float) -> void:
	if state == "title" and not book_open:
		pack.circle(delta)
	if state != "play":
		return
	hud.queue_redraw()
	if not landed:
		_fall(delta)
		return
	_move(delta)
	village.tick(delta)
	elapsed += delta
	hurt = maxf(0,hurt-delta)
	hit_time = maxf(0,hit_time-delta)
	message_time -= delta
	sky.update_light(elapsed)
	var found := drops.advance(delta,player.position)
	if found >= 0:
		if not gear.visible:
			slot = found
			gear.show()
		var item: Dictionary = Arsenal.ITEMS[found]
		var rank := drops.levels[found]
		_notice(item.title if not rank else "%s +%d   /   %s" % [item.title,rank,item.gift])
		sound.play("key")
	if elapsed >= GRACE:
		if horde.deployed == 0:
			horde.reinforcements(0,player.position)
		horde.advance(delta,player.position)
		if state != "play":
			return
		var inside := breached and player.position.z < Village.PORTAL.z - 0.3
		pack.advance(delta,player.position,pack.defeated < Curse.NAMES.size()-1 or inside)
	if state == "play" and gear.visible:
		swing = maxf(0,swing-delta*3.4)
		if click_slot >= 0 or attacking:
			_attack(click_slot if click_slot >= 0 else slot)
		gear.hold(slot,step_phase,swing,elapsed,drops.levels[slot])
	click_slot = -1

func _attack(choice: int) -> void:
	if drops.levels[choice] < 0 or elapsed < next_use[choice]:
		return
	var item: Dictionary = Arsenal.ITEMS[choice]
	next_use[choice] = elapsed + item.interval
	swing = 1.0
	sound.play(item.sound)
	if not breached and absf(player.position.z - Village.PORTAL.z) < 2.6 and _strike_door():
		return
	var defeated := pack.defeated
	if pack.attack(choice,drops.levels[choice],camera.global_position,-camera.global_basis.z) > 0:
		hit_time = 0.15
	if defeated != pack.defeated and state == "play":
		if drops.spoils(choice,pack.last_fall,player.position,randf()):
			_notice("Wypadło ulepszenie: " + item.title)

func _strike_door() -> bool:
	var start := camera.global_position
	var ray := PhysicsRayQueryParameters3D.create(start,start - camera.global_basis.z * 2.4,1)
	var hit := get_world_3d().direct_space_state.intersect_ray(ray)
	if hit.get("collider") != village.door:
		return false
	if pack.defeated < Curse.NAMES.size()-1:
		_notice("Pieczęć wrót   /   Pokonaj dziewięciu władców")
		return false
	breached = true
	pack.routes.open_panel(village.breach(),player.position)
	evade_direction = (Village.PORTAL + Vector3.FORWARD - player.position).slide(Vector3.UP).normalized()
	evade_wait = EVADE_COOLDOWN
	evade_queued = false
	sound.play("crack")
	return true

func _bitten(amount: int) -> void:
	super._hurt(amount)

func _hurt(amount: int) -> void:
	var before := life
	var id := pack.defeated
	super(House.impact(id,amount) if pack.boss else amount)
	if pack.boss and life < before:
		var leeched := House.siphon(id,before-life)
		pack.boss.hp = mini(pack.boss.max_hp,pack.boss.hp + leeched)

func _slain(id: int) -> void:
	life = mini(life+35,100)
	if pack.defeated == Curse.NAMES.size():
		_set_state("won")
		sound.play("win")
	else:
		horde.reinforcements(pack.defeated,player.position)
		_notice("%s   /   Pokonano" % Curse.NAMES[id])
		sound.play("key")
