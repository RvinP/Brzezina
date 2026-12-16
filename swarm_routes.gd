extends RefCounted

const CELL := 0.75
const STRIP := 4.5
const LOCAL_RADIUS := 3
const EMPTY: Array[AABB] = []
const CAMPUS := Rect2(-16.5, -18, 33, 46.5)

var points := PackedVector3Array()
var distance := PackedInt32Array()
var neighbors: Array[int]
var _sides: Array[int]
var _origin: Vector3
var _width: int
var _height: int
var _queue := PackedInt32Array()
var _blockers := PackedInt32Array()
var _links: Array[PackedInt32Array] = []
var _nearby: Array[Array] = []
var _solids: Array[AABB] = []
var _columns: Dictionary[int, Array] = {}
var _rows: Dictionary[int, Array] = {}
var _goal := -1
var _last_player := Vector3.INF

func _init(campus: Node3D, bounds := CAMPUS) -> void:
	_origin = Vector3(bounds.position.x, 0, bounds.position.y)
	_width = ceili(bounds.size.x / CELL) + 1
	_height = ceili(bounds.size.y / CELL) + 1
	_sides = [-1, 1, -_width, _width]
	neighbors = [0, -1, 1, -_width, _width, -_width - 1, -_width + 1, _width - 1, _width + 1]
	var size := _width * _height
	points.resize(size)
	distance.resize(size)
	distance.fill(-1)
	_queue.resize(size)
	_blockers.resize(size)
	_links.resize(size)
	_nearby.resize(size)
	for z in _height:
		for x in _width:
			var i := x + z * _width
			points[i] = _origin + Vector3(x, 0, z) * CELL
			_blockers[i] = int(x == 0 or x == _width - 1 or z == 0 or z == _height - 1)
	for collision: CollisionShape3D in campus.find_children("*", "CollisionShape3D", true, false):
		var box: BoxShape3D = collision.shape
		_set_solid(collision.global_transform * AABB(-box.size * 0.5, box.size), true)
	for i in size:
		if not _blockers[i]:
			_connect_cell(i, false)

func _connect_cell(i: int, reciprocal: bool) -> void:
	distance[i] = 0
	for offset in _sides:
		var next := i + offset
		if not _blockers[next]:
			_links[i].append(next)
			if reciprocal:
				_links[next].append(i)

func _index(strips: Dictionary[int, Array], low: float, high: float, box: AABB, add: bool) -> void:
	for i in range(roundi(low / STRIP), roundi(high / STRIP) + 1):
		if add:
			if not strips.has(i):
				strips[i] = []
			strips[i].append(box)
		else:
			strips[i].erase(box)

func _set_solid(box: AABB, add: bool) -> void:
	if add:
		_solids.append(box)
	else:
		_solids.erase(box)
	_index(_columns, box.position.x, box.end.x, box, add)
	_index(_rows, box.position.z, box.end.z, box, add)
	if box.end.y <= 0.05 or box.position.y >= 1.8:
		return
	var area := Rect2(box.position.x, box.position.z, box.size.x, box.size.z)
	area = area.grow(maxf(0.32, (CELL - minf(area.size.x, area.size.y)) * 0.5))
	var reach := area.grow(CELL)
	var first := cell(Vector3(reach.position.x, 0, reach.position.y))
	var last := cell(Vector3(reach.end.x, 0, reach.end.y))
	var span := last % _width - first % _width + 1
	for row in range(first, last + 1, _width):
		for dx in span:
			var i := row + dx
			var ground := Vector2(points[i].x, points[i].z)
			if not reach.has_point(ground):
				continue
			if add:
				_nearby[i].append(area)
			else:
				_nearby[i].erase(area)
			if area.has_point(ground):
				_blockers[i] += 1 if add else -1
				if not _blockers[i]:
					_connect_cell(i, true)

func open_panel(box: AABB, player: Vector3) -> void:
	if not _solids.has(box):
		return
	_set_solid(box, false)
	if _goal >= 0:
		_flood(_goal)
	_last_player = Vector3.INF
	chase(player)

func cell(p: Vector3) -> int:
	var x := clampi(roundi((p.x - _origin.x) / CELL), 1, _width - 2)
	var z := clampi(roundi((p.z - _origin.z) / CELL), 1, _height - 2)
	return x + _width * z

func chase(player: Vector3) -> void:
	if player == _last_player:
		return
	_last_player = player
	var goal := cell(player)
	if distance[goal] < 0:
		var center := Vector2i(goal % _width, floori(float(goal) / _width))
		var grid := Rect2i(1, 1, _width - 2, _height - 2)
		var local := Rect2i(center, Vector2i.ONE).grow(LOCAL_RADIUS).intersection(grid)
		goal = _approach(player, local, player.y * player.y + (LOCAL_RADIUS * CELL) ** 2)
		if goal < 0:
			goal = _approach(player, grid, INF)
	if _goal != goal:
		_flood(goal)

func _flood(goal: int) -> void:
	_goal = goal
	distance.fill(-1)
	distance[goal] = 0
	_queue[0] = goal
	var count := 1
	var cursor := 0
	while cursor < count:
		var current := _queue[cursor]
		cursor += 1
		var depth := distance[current] + 1
		for next in _links[current]:
			if distance[next] < 0:
				distance[next] = depth
				_queue[count] = next
				count += 1

func _approach(player: Vector3, area: Rect2i, limit: float) -> int:
	var nearest := -1
	var closest := INF
	var visible := -1
	var best := limit
	var eye := player + Vector3.UP
	if _goal >= 0:
		var previous := points[_goal].distance_squared_to(player)
		if previous < best and clear(eye, points[_goal] + Vector3.UP):
			visible = _goal
			best = previous
	for z in range(area.position.y, area.end.y):
		var first := z * _width + area.position.x
		for i in range(first, first + area.size.x):
			if distance[i] < 0:
				continue
			var gap := points[i].distance_squared_to(player)
			if gap >= best:
				continue
			if gap < closest:
				nearest = i
				closest = gap
			if clear(eye, points[i] + Vector3.UP):
				visible = i
				best = gap
	return nearest if visible < 0 and limit == INF else visible

func open_space(p: Vector3) -> bool:
	return _nearby[cell(p)].is_empty()

func towards(p: Vector3, player: Vector3) -> Vector3:
	var i := cell(p)
	if distance[i] < 0:
		var best := INF
		var nearest := i
		for offset in neighbors:
			var neighbor := i + offset
			if distance[neighbor] >= 0 and points[neighbor].distance_squared_to(p) < best:
				nearest = neighbor
				best = points[neighbor].distance_squared_to(p)
		i = nearest
	if distance[i] <= 1 or (distance[i] == 2 and _nearby[i].is_empty()):
		return player
	var step := 0
	for offset in _sides:
		if distance[i + offset] != distance[i] - 1:
			continue
		if step == 0:
			step = offset
		elif distance[i + step + offset] == distance[i] - 2:
			step += offset
			break
	return points[i + step]

func slide(p: Vector3, motion: Vector3) -> Vector3:
	var target := p + motion.limit_length(CELL * 0.5)
	var nearby := _nearby[cell(p)]
	for area: Rect2 in nearby:
		if p.z > area.position.y and p.z < area.end.y:
			if p.x <= area.position.x:
				target.x = minf(target.x, area.position.x)
			else:
				target.x = maxf(target.x, area.end.x)
	for area: Rect2 in nearby:
		if target.x > area.position.x and target.x < area.end.x:
			if p.z <= area.position.y:
				target.z = minf(target.z, area.position.y)
			else:
				target.z = maxf(target.z, area.end.y)
	return target

func _candidates(a: Vector3, b: Vector3) -> Array:
	var x := roundi(a.x / STRIP)
	if x == roundi(b.x / STRIP):
		return _columns.get(x, EMPTY)
	var z := roundi(a.z / STRIP)
	if z == roundi(b.z / STRIP):
		return _rows.get(z, EMPTY)
	return _solids

func landing(start: Vector3, end: Vector3) -> Vector3:
	var floor_start := Vector3(start.x, 0.18, start.z)
	var floor_end := Vector3(end.x, 0.18, end.z)
	for solid: AABB in _candidates(floor_start, floor_end):
		var hit = solid.intersects_segment(floor_start, floor_end)
		if hit != null:
			floor_end = hit.move_toward(floor_start, 0.22)
	floor_end.y = end.y
	return floor_end

func clear(a: Vector3, b: Vector3) -> bool:
	for solid: AABB in _candidates(a, b):
		if solid.intersects_segment(a, b) != null:
			return false
	return true
