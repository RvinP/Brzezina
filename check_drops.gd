extends SceneTree

const Village = preload("res://village.gd")
const Gear = preload("res://dawn_gear.gd")
const Drops = preload("res://dawn_drops.gd")
const Routes = preload("res://swarm_routes.gd")
var failures := 0

func _initialize() -> void:
	_run.call_deferred()

func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func _run() -> void:
	var village := Village.new()
	root.add_child(village)
	var gear := Gear.new()
	root.add_child(gear)
	var routes := Routes.new(village, Village.BOUNDS)
	routes.chase(Village.START)
	var items := Drops.new()
	root.add_child(items)
	items.setup(gear)
	_expect(items.levels.count(-1) == 12 and items.advance(0, Village.START) == -1, "Nowa próba bez sprzętu")
	var first := Vector3(0,0,20)
	_expect(items.drops.size() == 6 and items.advance(0, first + Vector3.UP*5) == -1, "Tylko sześć znalezisk, nic w locie")
	for round_index in 18:
		for site: Vector3 in Drops.SITES:
			var cell := routes.cell(site)
			_expect(routes.distance[cell] >= 0 and routes.points[cell].distance_to(site) < Drops.REACH, "Dojście do %s" % site)
			var slot := items.advance(0, routes.points[cell])
			_expect(slot >= 0 and items.levels[slot] == mini(round_index / 2,7), "Rotacja i limit przy %s" % site)
			if round_index < 2 and slot >= 0:
				gear.hold(slot,0,0,0)
				gear.hold(slot,1,1,1,7)
		if round_index == 0:
			_expect(items.levels[0] == 0 and items.levels.count(0) == 6, "Pewna szabla, bez duplikatów na starcie")
			_expect(items.advance(44.9,Village.START) == -1 and items.advance(0,first) == -1, "Powrót przed odnowieniem")
			_expect(items.advance(1,first) == -1 and items.advance(45,first) == -1, "Czekanie nie daje ulepszeń")
		if round_index == 1:
			_expect(items.levels.count(0) == 12, "Dostęp do całego arsenału przed pierwszą kopią")
		items.advance(45,Village.START)
	_expect(items.levels.count(7) == 12 and not items.spoils(0, first, first, 0), "Maksymalny poziom +7, bez zbędnego trofeum")
	items.free()
	var loot := Drops.new()
	root.add_child(loot)
	loot.setup(gear)
	loot.advance(0, first)
	var grave := Vector3(0,0,15)
	_expect(not loot.spoils(0,grave,grave,0.12) and loot.advance(0,grave) == -1, "Nie każdy władca zostawia łup")
	_expect(loot.spoils(0,grave,grave,0.119) and loot.advance(1,grave) == -1 and loot.levels[0] == 0, "Trofeum trzeba podnieść")
	loot.advance(0.5,Village.START)
	_expect(loot.advance(0.5,grave) == 0 and loot.levels[0] == 1, "Trofeum odblokowuje właściwość broni")
	loot.advance(90,Village.START)
	_expect(loot.advance(0,grave) == -1 and loot.levels[0] == 1, "Łup z władcy nie wraca")
	print("DROPS: failed=", failures)
	quit(int(failures != 0))
