extends Node3D

signal damage(amount: int)
signal slain(id: int)

const Routes = preload("res://swarm_routes.gd")
const Vampire = preload("res://vampire.gd")
const Curse = preload("res://malediction.gd")
const House = preload("res://bloodlines.gd")
const Arsenal = preload("res://arsenal.gd")
const Horde = preload("res://dawn_horde.gd")
const MINIONS := 16
const WINGED := [7, 9]
const ANKLE := Vector3(0, 0.18, 0)

enum Phase { DIVE, CHASE, VAULT, WINDUP, POUNCE, STUN }

class Hunter extends Node3D:
	var rig := Vampire.new()
	var hp := 0
	var max_hp: int
	var phase := Phase.DIVE
	var takeoff: Vector3
	var landing: Vector3
	var progress := 0.0
	var cooldown := 0.0
	var dash := 0.0
	var hurt := 0.0

	func prepare(id: int) -> void:
		hide()
		add_child(rig)
		rig.setup(id)
		max_hp = 160 + 52 * id if id >= 0 else 32
		scale = Vector3.ONE * (1.1 + 0.035 * id if id >= 0 else 1.0)

	func launch(kind: Phase, end: Vector3) -> void:
		phase = kind
		takeoff = position
		landing = end
		progress = 0.0
		face(end - position)

	func face(heading: Vector3) -> void:
		if heading.x != 0 or heading.z != 0:
			rotation.y = atan2(-heading.x, -heading.z)

var boss: Hunter
var horde: Horde
var last_fall: Vector3
var defeated := 0
var routes: Routes
var _curse := Curse.new()
var _foes: Array[Hunter] = []
var _perches: Array
var _last_perch := -1
var _rest := 0.0
var _reinforce := 0.0
var _protection := 0.0
var _orbit := 0.42

func setup(village) -> void:
	routes = Routes.new(village, village.BOUNDS)
	_perches = village.PERCHES
	add_child(_curse)
	_curse.setup(routes)
	for i in MINIONS + Curse.NAMES.size():
		var foe := Hunter.new()
		add_child(foe)
		foe.prepare(maxi(-1, i - MINIONS))
		_foes.append(foe)

func warm_up_shaders() -> void:
	var guard := _foes[MINIONS]
	guard.position = Vector3(0, -5, 5)
	guard.show()
	_curse.preview(guard.position)
	await RenderingServer.frame_post_draw
	guard.hide()
	_curse.cancel()

func circle(delta: float) -> void:
	_orbit = fposmod(_orbit + delta * 0.36, TAU)
	for i in WINGED.size():
		var foe := _foes[MINIONS + WINGED[i]]
		var angle := _orbit + i * PI
		var depth := sin(angle)
		foe.position = Vector3(8*cos(angle), 13.6-3*depth, -7+8*depth)
		foe.face(Vector3(-sin(angle),0,cos(angle)))
		foe.rig.pose(delta, 0, true, 0, 0)
		foe.show()

func end_circle() -> void:
	for id in WINGED:
		_foes[MINIONS + id].hide()

func _perch(foot: Vector3, used := 0) -> int:
	var best := INF
	var chosen := -1
	for i in _perches.size():
		if used & (1 << i):
			continue
		var end: Vector3 = _perches[i][1]
		var steps := routes.distance[routes.cell(end)]
		if steps < 0:
			continue
		var cost := steps * Routes.CELL + (12.0 if i == _last_perch else 0.0)
		if end.distance_squared_to(foot) < 36.0:
			cost += 14.0
		if cost < best:
			best = cost
			chosen = i
	return chosen

func _drop(foe: Hunter, index: int) -> void:
	foe.hp = foe.max_hp
	foe.cooldown = 0.0
	foe.hurt = 0.0
	foe.dash = 0.0
	if foe == boss and defeated == 9:
		foe.position = Vector3(0, 4, -35)
		foe.launch(Phase.DIVE, Vector3(0, 0, -34))
	else:
		_last_perch = index
		foe.position = _perches[index][0]
		foe.launch(Phase.DIVE, _perches[index][1])
	foe.show()

func _wave(foot: Vector3) -> void:
	var remaining := 4 + (defeated >> 1)
	var used := 0
	for i in MINIONS:
		if _foes[i].hp > 0:
			continue
		var index := _perch(foot, used)
		if index < 0:
			break
		_drop(_foes[i], index)
		used |= 1 << index
		remaining -= 1
		if remaining == 0:
			break

func advance(delta: float, foot: Vector3, allow_spawn := true) -> void:
	if defeated == Curse.NAMES.size():
		return
	if _rest > 0:
		_rest -= delta
		if _rest > 0 and not is_zero_approx(_rest):
			return
	if not boss and not allow_spawn:
		return
	routes.chase(foot)
	if not boss:
		boss = _foes[MINIONS + defeated]
		_drop(boss, 0 if defeated == 0 or defeated == 9 else _perch(foot))
		_reinforce = 1.5
		return
	_reinforce -= delta
	if _reinforce <= 0:
		_wave(foot)
		_reinforce = 2.45 - 0.08 * defeated
	var hit := 0
	for foe in _foes:
		if foe.hp > 0:
			hit = maxi(hit, _advance_foe(foe, delta, foot))
	if boss.phase != Phase.DIVE:
		hit = maxi(hit, _curse.advance(delta, defeated, boss.position, foot))
	_protection -= delta
	if hit > 0 and _protection <= 0:
		_protection = 0.3
		damage.emit(hit)

func _advance_foe(foe: Hunter, delta: float, foot: Vector3) -> int:
	var start := foe.position
	var hit := 0
	foe.hurt = maxf(0.0, foe.hurt - delta * 5.0)
	foe.cooldown -= delta
	foe.dash -= delta
	match foe.phase:
		Phase.CHASE:
			_chase(foe, delta, foot)
		Phase.STUN:
			foe.progress -= delta
			if foe.progress <= 0:
				foe.phase = Phase.CHASE
		Phase.WINDUP:
			foe.progress += delta / (0.53 - defeated * 0.015)
			if foe.progress >= 1.0:
				foe.launch(Phase.POUNCE, foe.landing)
		_:
			if _fly(foe, delta):
				if foe.phase == Phase.POUNCE:
					foe.cooldown = 1.25 - defeated * 0.04
					if foe.position.distance_squared_to(foot) <= 1.6 * 1.6 and routes.clear(foe.position + Vector3.UP, foot + Vector3.UP):
						hit = 7 + defeated if foe == boss else 4
				foe.phase = Phase.CHASE
	var charge := foe.progress if foe.phase == Phase.WINDUP else 0.0
	foe.rig.pose(delta, start.distance_to(foe.position) / delta, foe.position.y > 0, charge, foe.hurt)
	return hit

func _fly(foe: Hunter, delta: float) -> bool:
	var duration := 0.28
	var height := 0.52
	if foe.phase == Phase.DIVE:
		duration = 0.94
		height = 0.0 if foe == boss and defeated == 9 else 1.65 + foe.takeoff.y * 0.25
	elif foe.phase == Phase.VAULT:
		duration = 0.56
		height = 1.65
	foe.progress = minf(1.0, foe.progress + delta / duration)
	var t := foe.progress
	var travel := smoothstep(0.19, 0.81, t) if foe.phase == Phase.VAULT else t
	foe.position = foe.takeoff.lerp(foe.landing, travel) + Vector3.UP * (4.0 * height * t * (1.0 - t))
	return t == 1.0

func _lane(a: Vector3, b: Vector3) -> bool:
	var side := a.direction_to(b).cross(Vector3.UP) * 0.3
	return routes.clear(a, b) and routes.clear(a + side, b + side) and routes.clear(a - side, b - side)

func _approach_wall(foe: Hunter, target: Vector3) -> bool:
	var p := foe.position
	var end := p.move_toward(target, 6.0)
	var lip := routes.landing(p, end)
	if lip == end:
		return false
	var landing := lip.move_toward(target, 2.35)
	if not _lane(p + Vector3.UP, landing + Vector3.UP):
		return false
	var margin := p.direction_to(landing) * 0.38
	if not _lane(landing + ANKLE - margin, landing + ANKLE + margin):
		return false
	if p.distance_squared_to(lip) <= 1.35 * 1.35:
		foe.launch(Phase.VAULT, landing)
	return true

func _chase(foe: Hunter, delta: float, foot: Vector3) -> void:
	var target := Vector3(foot.x, 0, foot.z)
	var gap := foe.position.distance_to(target)
	if gap > 6.0 and foe.dash <= 0:
		foe.dash = 1.4
	var speed := 8.0 + 0.32 * defeated
	if foe == boss:
		speed = (speed + 0.6) * House.haste(defeated, foe.hp, foe.max_hp)
	if foe.dash > 1.04:
		speed *= 1.65
	var remaining := speed * delta
	while remaining > 0:
		var p := foe.position
		var step := minf(remaining, Routes.CELL * 0.5)
		remaining -= step
		if p.distance_squared_to(target) < 0.7 * 0.7:
			foe.face(target - p)
			foe.position = _backstep(p, target, step)
			continue
		var direct := (foe == boss or not routes.open_space(p)) and _approach_wall(foe, target)
		if foe.phase == Phase.VAULT:
			return
		if not direct and foe.cooldown <= 0 and p.distance_squared_to(target) <= 3.65 * 3.65:
			var end := target.move_toward(p, 0.95)
			if _lane(p + ANKLE, end + ANKLE) and routes.clear(p + Vector3.UP, foot + Vector3.UP):
				foe.launch(Phase.WINDUP, end)
				foe.face(target - p)
				return
		var goal := target if direct else routes.towards(p, target)
		foe.face(goal - p)
		var next := p.move_toward(goal, step)
		for i in MINIONS + 1:
			var other := boss if i == MINIONS else _foes[i]
			if other != foe and other.hp > 0 and other.position.distance_squared_to(next) < 0.8 * 0.8:
				next = _space(next, other.position, 0.8)
		next = _space(next, target, 0.95)
		foe.position = routes.slide(p, (next - p).limit_length(step))

func _backstep(p: Vector3, target: Vector3, step: float) -> Vector3:
	var away := (_space(p, target, 0.95) - p).limit_length(step)
	var back := routes.slide(p, away)
	if back.distance_squared_to(p) >= step * step * 0.25:
		return back
	var side := away.cross(Vector3.UP)
	var left := routes.slide(p, side)
	var right := routes.slide(p, -side)
	return left if left.distance_squared_to(target) > right.distance_squared_to(target) else right

func _space(point: Vector3, center: Vector3, radius: float) -> Vector3:
	var away := point - center
	away.y = 0
	if away.length_squared() >= radius * radius:
		return point
	var offset := Vector3.BACK if away == Vector3.ZERO else away.normalized()
	return Vector3(center.x, 0, center.z) + offset * radius

func _sweep(slot: int, rank: int, offset: Vector3, forward: Vector3, origin: Vector3) -> bool:
	var distance := offset.length_squared()
	var front := forward.dot(offset)
	var side := absf(forward.x * offset.z - forward.z * offset.x)
	match slot:
		0:
			return front >= 0.48 * Vector2(front, side).length() or (rank > 0 and front >= 0)
		2:
			return true
		3:
			return front >= 0 or (rank > 0 and -front <= 2.5 + 0.4 * rank)
		4:
			return distance >= 2.2 * 2.2 or rank > 0
		5:
			return (front >= 0 and side <= 0.85) or (rank > 0 and absf(front - 5.0) <= 1.1 and side <= 3.5 + rank)
		6:
			if front < 0:
				return false
			return side <= 0.7 or absf(side - front * 0.8) <= 0.9 or (rank > 0 and absf(side - front * 0.36) <= 0.7 + 0.05 * rank)
		7:
			if front >= 0 and side <= 1.5:
				return true
			var radius := 2.2 + 0.3 * rank
			var impact := origin + forward * 9.0
			return rank > 0 and impact.distance_squared_to(origin + offset) <= radius * radius and routes.clear(origin, impact) and routes.clear(impact, origin + offset)
		8:
			return distance <= 3.25 * 3.25 or distance >= 36.0 or (rank > 0 and minf(absf(front), side) <= 0.7 + 0.12 * rank)
		9:
			if front < 0 and rank == 0:
				return false
			front = absf(front)
			return Vector2(front - 1.0, side).length_squared() <= 25.0 and Vector2(front + 1.6, side).length_squared() >= 7.0
		10:
			var halo := 2.3 + 0.35 * rank
			return side <= 0.4 * front or (rank > 0 and distance <= halo * halo)
		11:
			return minf(absf(front), side) <= 1.1 or (rank > 0 and absf(absf(front) - side) <= 1.1 + 0.15 * rank)
	return false

func attack(slot: int, rank: int, origin: Vector3, direction: Vector3) -> int:
	var item: Dictionary = Arsenal.ITEMS[slot]
	var reach: float = item.reach
	var power: Vector2i = item.power
	var amount := power.x + power.y * rank
	var stun := 0.15 + 0.05 * rank if slot == 2 and rank > 0 else 0.0
	var ray := direction.normalized()
	var forward := Vector3(ray.x, 0, ray.z).normalized()
	var zombies := horde.deployed if horde else 0
	var nearest := -1
	var hits := 0
	for i in zombies + _foes.size():
		var aim: Vector3
		var size := 1.0
		if i < zombies:
			var zombie := horde.zombies[i]
			if zombie.dead or zombie.arrival:
				continue
			aim = zombie.position
		else:
			var foe := _foes[i - zombies]
			if foe.hp == 0 or foe.phase == Phase.DIVE:
				continue
			aim = foe.position
			size = foe.scale.y
		if slot == 1:
			var along := (aim + Vector3.UP * size - origin).dot(ray)
			if along < 0 or along > reach:
				continue
			var point := origin + ray * along
			aim.y += clampf(point.y - aim.y, 0.42 * size, 1.68 * size)
			if point.distance_to(aim) > 0.46 * size + 0.009 * along + 0.04 * rank:
				continue
			if not routes.clear(origin, point) or not routes.clear(origin, aim):
				continue
			if rank == 0:
				nearest = i
				reach = along
				continue
		else:
			aim.y += clampf(origin.y - aim.y, 0.42 * size, 1.68 * size)
			var offset := aim - origin
			if offset.length_squared() > reach * reach or not _sweep(slot, rank, offset, forward, origin):
				continue
			if not routes.clear(origin, aim):
				continue
		_strike(i, zombies, origin, amount, stun)
		hits += 1
	if nearest >= 0:
		_strike(nearest, zombies, origin, amount, stun)
		return 1
	return hits

func _strike(index: int, zombies: int, origin: Vector3, amount: int, stun: float) -> void:
	if index < zombies:
		horde.smite(index, origin)
		return
	var foe := _foes[index - zombies]
	if foe == boss:
		amount = House.after_ward(defeated, foe.hp, foe.max_hp, amount)
	foe.hp = maxi(0, foe.hp - amount)
	foe.hurt = 1.0
	if foe.hp > 0:
		if stun > 0 and foe.position.y == 0:
			foe.phase = Phase.STUN
			foe.progress = stun
		return
	foe.hide()
	if foe != boss:
		_reinforce = maxf(_reinforce, 1.5)
		return
	for i in MINIONS:
		_foes[i].hide()
		_foes[i].hp = 0
	_curse.cancel()
	last_fall = foe.position
	boss = null
	_rest = 2.0
	_protection = 0.0
	defeated += 1
	slain.emit(defeated - 1)
