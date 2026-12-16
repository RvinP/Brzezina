extends "res://check_dawn.gd"

func _traverse(z: float) -> void:
	await _look(Vector3(0,1.55,z),0.52)
	_event(KEY_SHIFT,true)
	_event(KEY_W,true)
	var jumped := false
	for i in 300:
		var here: float = game.player.position.z
		if absf(here-z) < 0.1:
			break
		if not jumped and absf(here+2) < 3.05:
			_press(KEY_SPACE)
			jumped = true
		await physics_frame
	_event(KEY_W,false)
	_event(KEY_SHIFT,false)
	await _hold(0.12)
	_expect(absf(game.player.position.z-z) < 0.22,"Skok nad murem w drodze do " + str(z))

func _duel(id: int) -> void:
	var target = game.pack.boss
	var ticks := 0
	while game.state == "play" and game.pack.boss == target and ticks < 1500:
		var gap: float = target.position.distance_to(game.player.position)
		var point: Vector3 = target.position + Vector3.UP*target.scale.y*1.14
		if ticks == 0:
			await _look(point,0.42)
		if ticks % 4 == 0:
			for weapon in [2,0,1]:
				if game.elapsed >= game.next_use[weapon] and gap < [3.7,55.0,6.25][weapon]:
					_press(KEY_1 + weapon)
					_click()
					break
		await _look(point,1.0/60)
		ticks += 1
	print("DUEL: %d | %.2fs | life=%d | %s | %s" % [id+1,game.elapsed,game.life,game.player.position,game.drops.levels])
	_expect(game.pack.defeated == id+1,"Koniec pojedynku %d" % (id+1))

func _breach() -> void:
	var door: Vector3 = game.village.door.position
	await _look(door,0.52)
	await _hold(1.65)
	_press(KEY_2)
	_click()
	await _hold(0.2)
	_expect(not game.breached and not game.pack.boss,"Z daleka nie da się otworzyć przejścia ani rozpocząć finału")
	await _go(0,-26,true)
	await _look(door,0.2)
	var route = game.pack.routes
	var altar := Vector3(0,0,-34)
	_expect(route.distance[route.cell(altar)] < 0,"Nawa odcięta przed wyłamaniem")
	_press(KEY_1)
	_click()
	await physics_frame
	_expect(game.breached and game.player.position.z > door.z and not game.pack.boss,"Cios otwiera drzwi bez teleportacji")
	_press(KEY_ESCAPE)
	var frozen: Vector3 = game.player.position
	await _hold(0.3)
	_expect(game.player.position == frozen and not game.pack.boss,"Pauza zatrzymuje wtargnięcie")
	_press(KEY_ESCAPE)
	await _hold(0.3)
	_expect(game.player.position.z < door.z and game.pack.boss != null,"Pęd przez próg uruchamia finał")
	_expect(route.distance[route.cell(Vector3(0,0,-24))] >= 0,"Horda ma trasę przez otwarte wrota")
	print("BREACH: ",game.player.position," | deployed=",game.horde.deployed)

func _run() -> void:
	await _open()
	await _hold(1.2)
	_press(KEY_R)
	await _hold(2.4)
	_press(KEY_ESCAPE)
	await _hold(0.45)
	_press(KEY_ENTER)
	await _hold(1.65)
	await _traverse(-16)
	_expect(game.drops.levels.slice(0,3) == [0,0,0],"Trzy różne bronie na trakcie")
	await _look(Vector3(3,4,0),0.5)
	for id in 10:
		if id == 9:
			await _breach()
		for i in 720:
			if game.pack.boss or game.state != "play":
				break
			await physics_frame
		if not game.pack.boss or game.state != "play":
			break
		_expect(game.pack.defeated == id,"Kolejność rodów")
		await _duel(id)
		if failures > 0:
			break
		if id < 9:
			_expect(game.state == "play" and not game.pack.boss,"Wytchnienie bez przedwczesnego zwycięstwa")
			await _look(Vector3(0,2,-14),0.65)
	_expect(game.state == "won" and game.pack.defeated == 10 and not game.pack.boss,"Wszystkie rody pokonane")
	var result := "DAWN: %s | %.2fs | bosses=%d" % [game.state,game.elapsed,game.pack.defeated]
	await _hold(2.5)
	if not OS.get_cmdline_user_args().has("--film"):
		await _transition(KEY_ENTER)
		_expect(game.state == "play" and game.elapsed == 0 and game.pack.defeated == 0 and game.drops.levels.count(-1) == 12 and not game.breached,"Brak dziedziczenia sprzętu i wyłomu po zwycięstwie")
	print(result," | failed=",failures)
	quit(int(failures > 0))
