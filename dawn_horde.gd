extends "res://swarm.gd"

const Bodies = preload("res://revenants.gd")
const WAVES := [200, 12, 12, 12, 16, 16, 16, 20, 20, 20]

var bodies: Bodies
var _next_bite := 0.0

func prepare_hunt(shared_routes: Routes) -> void:
	_prepare_routes(shared_routes)
	var capacity := 0
	for count: int in WAVES:
		capacity += count
	bodies = Bodies.new()
	add_child(bodies)
	bodies.setup(zombies, routes, capacity)
	struck.connect(bodies.impact)

func reinforcements(defeated: int, foot: Vector3) -> void:
	reinforce(WAVES[defeated], foot)
	bodies.pose(0.0, zombies, foot)

func advance(delta: float, foot: Vector3) -> void:
	super(delta, foot)
	bodies.pose(delta, zombies, foot)

func _bite(_arms: int) -> void:
	if _clock >= _next_bite:
		_next_bite = _clock + 1.7
		damage.emit(3)

func smite(i: int, origin: Vector3) -> void:
	var zombie := zombies[i]
	if zombie.dead or zombie.arrival:
		return
	var hit := Hit.new()
	hit.index = i
	hit.part = "head"
	hit.point = zombie.position + HEAD
	hit.ray = origin.direction_to(hit.point)
	_impact(hit)
