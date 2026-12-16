extends SceneTree

const Curse = preload("res://malediction.gd")
const Routes = preload("res://swarm_routes.gd")
const STEP := 1.0 / 30.0
const SOURCE := Vector3(0, 0, -8)
const AIM := Vector3.ZERO
const PATHS := [
	[Vector3(0, 0, -1.7), Vector3(0, 0, -2.5)],
	[Vector3(2.95, 0, 0), Vector3(0, 0, -1.5)],
	[Vector3(0, 0, 6), Vector3(1.3, 0, 0)],
	[Vector3(6.7, 0, 0), Vector3(1.4, 0, 1.4)],
	[Vector3(4.8, 0, -1.6), Vector3(0, 0, -2)],
	[Vector3(4.5, 0, -1.4), Vector3(1.25, 0, 0)],
	[Vector3(5, 0, 0), Vector3(2.45, 0, 0)],
	[Vector3(-1.85, 0, 3.38), Vector3(2, 0, 0)],
	[Vector3(-2.6, 0, 0), Vector3(0, 0, 2.95)],
	[Vector3(4.8, 0, 0), Vector3(2.9, 0, 0)]
]

var failures := 0
var field := Curse.new()
var shelter := Curse.new()

func _initialize() -> void:
	_run.call_deferred()

func _expect(condition: bool, id: int, label: String) -> void:
	if not condition:
		failures += 1
		push_error("%s: %s" % [Curse.NAMES[id], label])

func _run() -> void:
	var yard := StaticBody3D.new()
	root.add_child(yard)
	root.add_child(field)
	root.add_child(shelter)
	var bounds := Rect2(-10, -10, 20, 22)
	field.setup(Routes.new(yard, bounds))
	var wall := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6, 3, 0.4)
	wall.shape = box
	wall.position = Vector3(3.2, 1.5, -4)
	yard.add_child(wall)
	shelter.setup(Routes.new(yard, bounds))
	for id in PATHS.size():
		_cadence(id)
		_cover(id)
		_expect(_strike(field, id, PATHS[id][0]) == 7 + id, id, "Trafienie poza punktem celowania")
		_expect(_strike(field, id, PATHS[id][1]) == 0, id, "Unik w lukę wzoru")
	_expect(_strike(field, 0, Vector3(-4, 0, -2.2)) == 0, 0, "Widmo nie parzy")
	_expect(_strike(field, 0, Vector3(-6, 0, -2.2)) == 0, 0, "Krawędź widma nie parzy")
	for side in [-1, 1]:
		_expect(_strike(field, 1, Vector3(5 * side, 0, -2)) == 0, 1, "Oba widma są bezpieczne")
		_expect(_strike(field, 1, Vector3(6.8 * side, 0, -2)) == 0, 1, "Krawędzie obu widm są bezpieczne")
	_expect(_strike(field, 4, Vector3.UP * 0.8) == 0, 4, "Skok nad cierniami")
	print("CURSES: failed=", failures)
	quit(int(failures != 0))

func _strike(curse: Curse, id: int, destination: Vector3, caster := SOURCE) -> int:
	curse.cancel()
	var damage := curse.advance(STEP, id, SOURCE, AIM)
	for frame in 42:
		damage += curse.advance(STEP, id, caster, destination)
	return damage

func _cadence(id: int) -> void:
	field.cancel()
	var damage := 0
	for frame in 18:
		damage += field.advance(STEP, id, SOURCE, AIM)
	for frame in 120:
		damage += field.advance(0.0, id, SOURCE, AIM)
	_expect(damage == 0 and field.visible, id, "Zapowiedź trwa bez obrażeń podczas pauzy")
	field.cancel()
	_expect(not field.visible, id, "Po zwycięstwie znak znika od razu")
	var first := -1
	var second := -1
	for frame in 120:
		var hit := field.advance(STEP, id, SOURCE, AIM)
		if hit != 0:
			_expect(hit == 7 + id, id, "Jeden cios także na przecięciu pól")
			if first < 0:
				first = frame
			else:
				second = frame
				break
	_expect(first >= 21 and first <= 38, id, "Nowy pojedynek zaczyna się pełną zapowiedzią")
	_expect(second - first >= 44 and second - first <= 79, id, "Odstęp między uderzeniami")

func _cover(id: int) -> void:
	var corner := Vector3.RIGHT * 0.6
	shelter.cancel()
	field.cancel()
	var blocked := 0
	var warning := false
	for frame in 45:
		blocked += shelter.advance(STEP, id, SOURCE, corner)
		blocked += field.advance(STEP, id, SOURCE, Vector3(0, 0, 10.1))
		warning = warning or shelter.visible or field.visible
	_expect(blocked == 0 and not warning, id, "Ściana i dystans blokują rzucenie klątwy")
	_expect(_strike(shelter, id, AIM) == 7 + id, id, "Obok ściany wciąż grozi trafienie")
	_expect(_strike(field, id, corner) > 0, id, "Bez muru pół kroku nie wystarczy")
	_expect(_strike(shelter, id, corner) == 0, id, "Gracz zdążył za róg")
	_expect(_strike(shelter, id, corner, SOURCE + Vector3.LEFT) == 0, id, "Ruch wroga nie przenosi znaku przez mur")
	_expect(_strike(shelter, id, AIM, SOURCE + Vector3.RIGHT) == 0, id, "Rzucający zniknął za murem")
	_expect(_strike(field, id, AIM, Vector3(0, 0, -18.1)) == 0, id, "Zasięg obowiązuje też w chwili ciosu")
