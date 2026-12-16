extends SceneTree

const Horde = preload("res://dawn_horde.gd")
const Routes = preload("res://swarm_routes.gd")

var failures := 0
var damage := 0

func _initialize() -> void:
	_run.call_deferred()

func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func _run() -> void:
	var yard := StaticBody3D.new()
	root.add_child(yard)
	var wall := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(54, 3, 0.2)
	wall.shape = box
	wall.position = Vector3.UP * 1.5
	yard.add_child(wall)
	var routes := Routes.new(yard, Rect2(-27, -27, 54, 54))
	var horde := Horde.new()
	root.add_child(horde)
	horde.damage.connect(func(amount: int): damage += amount)
	var foot := Vector3(0, 0, -0.45)
	horde.prepare_hunt(routes)
	horde.reinforcements(0, foot)
	_expect(horde.living >= 180, "Setki nieumarłych już przy pierwszym pojedynku")
	for zombie in horde.zombies:
		_expect(zombie.position.z < 0 and zombie.position.distance_squared_to(foot) >= 36, "Horda po dostępnej stronie, z miejscem na ucieczkę")
	horde.zombies[0].position = Vector3(-0.4, 0, 0.45)
	horde.zombies[1].position = Vector3(0.4, 0, 0.45)
	horde.advance(1.0 / 60, foot)
	_expect(damage == 0, "Drzwi chronią przed hordą")
	routes.open_panel(wall.global_transform * AABB(-box.size * 0.5, box.size), foot)
	wall.free()
	horde.advance(1.0 / 60, foot)
	_expect(damage == 3, "Po wyłomie dwa jednoczesne ataki ranią tylko raz")
	for defeated in range(1, 10):
		var first := horde.deployed
		horde.reinforcements(defeated, foot)
		var victim := horde.zombies[first]
		_expect(victim.position.distance_squared_to(foot) >= 36, "Posiłki nie pojawiają się przy graczu")
		var before := horde.living
		horde.smite(first, foot + Vector3.UP)
		horde.smite(first, foot + Vector3.UP)
		_expect(victim.dead and horde.living == before - 1, "Dwa efekty na jednym celu dają jedno pokonanie")
		_expect(horde.bodies._remnants.back().start.distance_to(victim.position + Horde.HEAD) < 0.6, "Trafienie posiłków w pierwszej klatce przy postaci")
	print("CHECK_DAWN_HORDE: failed=", failures)
	quit(int(failures != 0))
