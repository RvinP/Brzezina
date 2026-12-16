extends "res://replay.gd"

const House = preload("res://bloodlines.gd")

func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func _open() -> void:
	change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await scene_changed
	await _hold(0.2)
	game = current_scene

func _transition(code: int) -> void:
	_press(code)
	await _hold(0.25)
	game = current_scene

func _families() -> void:
	_expect(House.impact(2,10) > 10 and House.impact(3,10) > House.impact(2,10),"Silniejsze uderzenia drugiego rodu")
	_expect(House.after_ward(5,51,100,20) < House.after_ward(4,51,100,20) and House.after_ward(5,50,100,20) == 20,"Pęknięcie pancerza")
	_expect(House.haste(6,51,100) == 1 and House.haste(7,50,100) > House.haste(6,50,100) and House.haste(6,50,100) > 1,"Przyspieszenie po zranieniu")
	_expect(House.siphon(9,12) > House.siphon(8,12) and House.siphon(8,12) > 0 and House.siphon(7,12) == 0,"Picie krwi tylko w ostatnim rodzie")

func _run() -> void:
	_families()
	await _open()
	_expect(game.state == "title" and game.elapsed == 0,"Nowe menu")
	var hunter = game.pack._foes[game.pack.MINIONS + game.pack.WINGED[0]]
	var start: Vector3 = hunter.position
	await _hold(0.25)
	_expect(hunter.visible and hunter.position != start and not game.pack.boss and game.life == 100,"Lot w tle bez walki")
	_press(KEY_R)
	await _hold(0.2)
	_expect(game.book_open and game.state == "title", "Bez zmiany sceny w księdze")
	_click()
	_expect(not game.book_open and game.state == "title", "Zamknięcie księgi bez startu")
	_click()
	_event(KEY_W,true)
	_press(KEY_Q)
	await _hold(0.35)
	_event(KEY_W,false)
	_press(KEY_ESCAPE)
	var frozen: Vector3 = game.player.position
	await _hold(0.3)
	_expect(game.state == "pause" and frozen.y > 0 and frozen == game.player.position and game.elapsed == 0,"Pauza nad ziemią")
	for foe in game.pack._foes:
		_expect(not foe.visible, "Po opuszczeniu menu nie ma wampirów przed rozpoczęciem polowania")
	_press(KEY_ESCAPE)
	await _hold(1.45)
	_expect(game.landed and game.elapsed < 0.4 and absf(game.player.position.z-24.0) < 0.05 and game.evade_wait == 0,"Odliczanie dopiero na ziemi")
	_press(KEY_2)
	_click()
	await _hold(0.1)
	_expect(not game.gear.visible and game.slot == 0 and game.drops.levels.count(-1) == 12,"Start bez broni")
	await _go(0,14,true)
	_expect(game.drops.levels.count(0) == 1 and game.drops.levels[0] == 0 and game.gear.visible,"Jedna pewna szabla")
	await _go(0,7,true)
	_press(KEY_2)
	_click()
	await _hold(0.1)
	_expect(game.slot == 1 and game.swing > 0 and game.drops.levels.count(0) == 2, "Zmiana i użycie kuszy bez darmowych ulepszeń")
	var wheel := InputEventMouseButton.new()
	wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
	wheel.pressed = true
	root.push_input(wheel,true)
	_expect(game.slot == 0,"Rolka omija nieodblokowane bronie")
	game.player.position = Vector3(0,0,-26)
	await _look(game.village.door.position,0.2)
	_click()
	await _hold(0.2)
	_expect(not game.breached and game.evade_wait == 0,"Nienaruszone wrota przed dziewiątym zwycięstwem")
	game.player.position = Vector3(0,0,7)
	await _hold(11.9-game.elapsed)
	_press(KEY_ESCAPE)
	var time: float = game.elapsed
	await _hold(1.0)
	_expect(game.elapsed == time and not game.pack.boss and game.horde.deployed == 0 and game.life == 100,"Pełne 12 sekund bez przeciwników")
	_press(KEY_ESCAPE)
	await _hold(0.25)
	_expect(game.pack.boss != null and game.pack.defeated == 0 and game.horde.living == 200,"Pierwsze polowanie po 12 sekundach")
	_press(KEY_ESCAPE)
	var position: Vector3 = game.pack.boss.position
	await _hold(0.35)
	_expect(position == game.pack.boss.position,"Zatrzymanie ataku w powietrzu")
	_press(KEY_ESCAPE)
	await _hold(35)
	_expect(game.life == 0 and game.state == "lost" and game.pack.defeated == 0,"Brak obrony kończy polowanie")
	await _transition(KEY_ENTER)
	_expect(game.state == "play" and not game.landed and game.drops.levels.count(-1) == 12 and game.life == 100,"Nowy upadek po porażce")
	await _hold(1.55)
	game.player.position = Vector3(0,0,7)
	_click()
	await _hold(0.1)
	_expect(game.drops.levels.count(-1) == 11 and game.slot == 1 and game.swing == 0, "Klik bez broni przy podnoszeniu kuszy nie wywołuje ataku szablą")
	_click()
	await _hold(0.1)
	_expect(game.swing > 0 and game.next_use[1] > game.elapsed, "Następny klik używa zdobytej kuszy")
	_press(KEY_ESCAPE)
	await _transition(KEY_M)
	_expect(game.state == "title" and game.elapsed == 0, "Porzucenie łowów")
	print("DAWN CHECK: failed=",failures)
	quit(int(failures > 0))
