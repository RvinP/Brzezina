extends Node3D

signal damage(amount: int)
signal struck(index: int, part: String, point: Vector3, direction: Vector3, dead: bool)

const Routes = preload("res://swarm_routes.gd")
const START := Vector3(0, 0, 25)
const SPACING := 0.69
const REACH := 2.45
const HOP := 4.0
const ZONES := ["torso", "left", "right"]
const NOVA_RADIUS := 5.5
const HEAD := Vector3(0, 1.63, 0)
const TORSO := AABB(Vector3(-0.215, 0.61, -0.16), Vector3(0.43, 0.84, 0.32))
const LEFT := AABB(Vector3(0.215, 0.89, -0.11), Vector3(0.21, 0.57, 0.35))
const RIGHT := AABB(Vector3(-0.425, 0.89, -0.11), Vector3(0.21, 0.57, 0.35))

class Arrival:
	var at: float
	var window := Vector3.ZERO

class Zombie:
	var arrival: Arrival
	var position: Vector3
	var yaw: float
	var left := true
	var right := true
	var head := true
	var dead := false
	var stride: float
	var speed: float
	var flank: float
	var shove := Vector3.ZERO
	var cooldown := 0.0
	var next: int

class Hit:
	var index: int
	var part: String
	var point: Vector3
	var ray: Vector3

var zombies: Array[Zombie] = []
var living := 0
var routes: Routes
var _first := PackedInt32Array()
var _starts := PackedInt32Array()
var _rng := RandomNumberGenerator.new()
var _windows: Array[Vector3]
var _next_window := 0
var _clock := 0.0
var _pending := 0
var deployed: int:
	get: return zombies.size() - _pending

func setup(campus: Node3D) -> void:
	prepare(campus, Routes.CAMPUS)
	_deploy(240, START, true)

func prepare(campus: Node3D, bounds: Rect2) -> void:
	_prepare_routes(Routes.new(campus, bounds))

func _prepare_routes(shared_routes: Routes) -> void:
	zombies.clear()
	living = 0
	_next_window = 0
	_clock = 0.0
	_pending = 0
	routes = shared_routes
	_first.resize(routes.points.size())
	_starts.resize(routes.points.size())
	_rng.seed = 1904

func reinforce(count: int, player_position: Vector3) -> void:
	_deploy(count, player_position, false)

func _deploy(count: int, player_position: Vector3, classic: bool) -> void:
	routes.chase(player_position)
	var player := Vector3(player_position.x, 0, player_position.z)
	_first.fill(-1)
	for i in deployed:
		var zombie := zombies[i]
		if zombie.arrival:
			continue
		var cell := routes.cell(zombie.position)
		for offset in routes.neighbors:
			_first[cell + offset] = 0
	var remaining := 0
	for i in range(0, routes.points.size(), 2 if classic else 1):
		var p := routes.points[i]
		if routes.distance[i] < 0 or _first[i] >= 0 or p.distance_squared_to(player) < 36.0:
			continue
		if classic and absf(p.x) < 1.2 and p.z > 15.0:
			continue
		_starts[remaining] = i
		remaining += 1
	assert(remaining >= count - int(classic), "Za mało miejsc dla hordy")
	for i in range(deployed, deployed + count):
		var zombie := Zombie.new()
		if classic and i == 0:
			zombie.position = Vector3(0, 0, 18)
		else:
			remaining -= 1
			var index := _rng.randi_range(0, remaining)
			zombie.position = routes.points[_starts[index]]
			_starts[index] = _starts[remaining]
		var facing := player - zombie.position
		zombie.yaw = atan2(facing.x, facing.z)
		_recruit(zombie, i)
		zombies.insert(i, zombie)
	living += count

func _recruit(zombie: Zombie, i: int) -> void:
	zombie.stride = _rng.randf_range(0, TAU)
	zombie.speed = _rng.randf_range(1.25, 2.45)
	if i % 3 == 1:
		zombie.flank = 0.58 if i % 2 else -0.58

func stream(windows: Array[Vector3], count: int, pack: int, interval: float) -> void:
	_windows = windows
	var i := deployed
	for n in count:
		var zombie := Zombie.new()
		zombie.arrival = Arrival.new()
		zombie.arrival.at = _clock + (n / pack) * interval
		while i < zombies.size() and zombies[i].arrival.at <= zombie.arrival.at:
			i += 1
		zombies.insert(i, zombie)
		i += 1
	_pending += count
	living += count

func _descend(zombie: Zombie, delta: float) -> void:
	var window := zombie.arrival.window
	var t := minf(1.0, _clock - zombie.arrival.at)
	zombie.position = Vector3(window.x - signf(window.x) * 1.8 * t, window.y * (1.0 - t*t), window.z)
	zombie.stride += delta * 4.0
	if t == 1.0:
		zombie.arrival = null

func advance(delta: float, player: Vector3) -> void:
	_clock += delta
	while _pending and zombies[deployed].arrival.at <= _clock:
		var zombie := zombies[deployed]
		_recruit(zombie, deployed)
		zombie.arrival.window = _windows[_next_window]
		zombie.yaw = -signf(zombie.arrival.window.x) * PI / 2
		_next_window = (_next_window + 1) % _windows.size()
		_pending -= 1
	var target := Vector3(player.x, 0, player.z)
	routes.chase(player)
	_first.fill(-1)
	for i in deployed:
		var zombie := zombies[i]
		if zombie.arrival:
			_descend(zombie, delta)
			if zombie.arrival:
				continue
		if not zombie.dead:
			var cell := routes.cell(zombie.position)
			zombie.next = _first[cell]
			_first[cell] = i
	for i in deployed:
		var zombie := zombies[i]
		if zombie.dead or zombie.arrival:
			continue
		var p := zombie.position
		var direction := p.direction_to(routes.towards(p, target))
		var gap := p.distance_squared_to(target)
		if zombie.flank != 0 and gap > 2.25 and gap < 36 and routes.open_space(p):
			direction = (direction + direction.cross(Vector3.UP) * zombie.flank).normalized()
		zombie.yaw = lerp_angle(zombie.yaw, atan2(direction.x, direction.z), minf(1, delta * 10))
		var motion := direction * zombie.speed * delta
		if zombie.shove != Vector3.ZERO:
			motion = zombie.shove * delta
			zombie.shove = zombie.shove.move_toward(Vector3.ZERO, delta * 16)
		var next := _separate(zombie, p + motion)
		var away := next - target
		if away.length_squared() < 0.82 * 0.82 and player.y < 1.45:
			next = target + (away.normalized() if away != Vector3.ZERO else Vector3.BACK) * 0.82
		zombie.position = routes.slide(p, next - p)
		var pressure := next - zombie.position
		if pressure.length_squared() > 0.0001:
			var side := pressure.cross(Vector3.UP).normalized()
			if side.dot(motion) < 0:
				side = -side
			zombie.position = routes.slide(zombie.position, side * minf(delta * zombie.speed, pressure.length()))
		zombie.stride += p.distance_to(zombie.position) * 5.0
		zombie.cooldown -= delta
		var arms := int(zombie.left) + int(zombie.right)
		if arms and zombie.cooldown <= 0 and player.y < 1.0 and zombie.position.distance_squared_to(target) < 1.1:
			if routes.clear(zombie.position + Vector3.UP, player + Vector3.UP):
				zombie.cooldown = 1.1
				_bite(arms)

func _bite(arms: int) -> void:
	damage.emit(4 * arms)

func _separate(zombie: Zombie, next: Vector3) -> Vector3:
	var cell := routes.cell(zombie.position)
	for offset in routes.neighbors:
		var i := _first[cell + offset]
		while i >= 0:
			var other := zombies[i]
			if other != zombie:
				var gap := next - other.position
				if gap.length_squared() < SPACING * SPACING:
					next = other.position + (gap.normalized() if gap != Vector3.ZERO else Vector3.RIGHT) * SPACING
			i = other.next
	return next

func strike(origin: Vector3, direction: Vector3, nova: bool) -> String:
	if nova:
		return _pulse(origin)
	var hit := _aim(origin, direction.normalized(), REACH)
	return _impact(hit) if hit else ""

func spark(origin: Vector3, direction: Vector3) -> String:
	var hit := _aim(origin, direction.normalized(), 54.0)
	return _impact(hit) if hit else ""

func slash(origin: Vector3, direction: Vector3) -> String:
	var ray := direction.normalized()
	var flat := Vector3(ray.x, 0, ray.z)
	var result := ""
	for i in deployed:
		var zombie := zombies[i]
		if zombie.dead or zombie.arrival:
			continue
		var offset := zombie.position - origin
		offset.y = 0
		if offset.length_squared() > 3.2 * 3.2:
			continue
		var side := offset.normalized()
		if side.dot(flat.normalized()) < 0.5:
			continue
		var hit := _trace(i, origin, ray, 2.7)
		if not hit:
			var sweep := side * flat.length() + Vector3.UP * ray.y
			hit = _trace(i, origin, sweep, 2.7)
		if hit:
			result = _impact(hit)
	return result

func stars(origin: Vector3, direction: Vector3) -> String:
	var hit := _aim(origin, direction.normalized(), 24.0)
	if not hit:
		return ""
	var result := hit.part
	var marked: Array[int] = []
	while hit:
		_impact(hit)
		marked.append(hit.index)
		if marked.size() == 3:
			break
		var next: Hit
		var best := HOP
		for i in deployed:
			var zombie := zombies[i]
			if zombie.dead or zombie.arrival or i in marked:
				continue
			var target := zombie.position + (HEAD if hit.part == "head" else Vector3.UP * 1.2)
			if hit.point.distance_squared_to(target) > (best + 0.5) * (best + 0.5):
				continue
			var candidate := _trace(i, hit.point, hit.point.direction_to(target), best)
			if candidate:
				next = candidate
				best = hit.point.distance_to(next.point)
		hit = next
	return result

func _aim(origin: Vector3, ray: Vector3, reach: float) -> Hit:
	var nearest: Hit
	for i in deployed:
		var zombie := zombies[i]
		if zombie.dead or zombie.arrival:
			continue
		var offset := zombie.position + Vector3.UP - origin
		var along := offset.dot(ray)
		if along < -1 or along > reach + 1 or offset.cross(ray).length_squared() > 1:
			continue
		var hit := _trace(i, origin, ray, reach)
		if hit:
			nearest = hit
			reach = origin.distance_to(hit.point)
	return nearest

func _trace(i: int, origin: Vector3, ray: Vector3, reach: float) -> Hit:
	var zombie := zombies[i]
	var inverse := Basis(Vector3.UP, -zombie.yaw)
	var a := inverse * (origin - zombie.position)
	var b := a + inverse * ray * reach
	var part := ""
	var head := Geometry3D.segment_intersects_sphere(a, b, HEAD, 0.175)
	if not head.is_empty():
		reach = a.distance_to(head[0])
		part = "head"
	for zone: String in ZONES:
		if (zone == "left" and not zombie.left) or (zone == "right" and not zombie.right):
			continue
		var box := TORSO if zone == "torso" else (LEFT if zone == "left" else RIGHT)
		var point = box.intersects_segment(a, b)
		if point != null and a.distance_to(point) < reach:
			reach = a.distance_to(point)
			part = zone
	if part.is_empty() or not routes.clear(origin, origin + ray * reach):
		return null
	var hit := Hit.new()
	hit.index = i
	hit.part = part
	hit.point = origin + ray * reach
	hit.ray = ray
	return hit

func _impact(hit: Hit) -> String:
	var zombie := zombies[hit.index]
	match hit.part:
		"left": zombie.left = false
		"right": zombie.right = false
		"torso": zombie.shove = Vector3(hit.ray.x, 0, hit.ray.z).normalized() * 6.5
		"head":
			zombie.head = false
			zombie.dead = true
			living -= 1
	struck.emit(hit.index, hit.part, hit.point, hit.ray, zombie.dead)
	return hit.part

func _pulse(center: Vector3) -> String:
	var result := ""
	for i in deployed:
		var zombie := zombies[i]
		if zombie.dead or zombie.arrival:
			continue
		var target := zombie.position + Vector3.UP * 0.85
		var distance := Vector2(target.x - center.x, target.z - center.z)
		if distance.length_squared() > NOVA_RADIUS * NOVA_RADIUS:
			continue
		if routes.clear(center, target):
			var hit := Hit.new()
			hit.index = i
			hit.part = "head"
			hit.point = zombie.position + HEAD
			hit.ray = center.direction_to(target)
			result = _impact(hit)
	return result
