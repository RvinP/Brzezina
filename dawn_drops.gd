extends Node3D

const Gear = preload("res://dawn_gear.gd")
const Arsenal = preload("res://arsenal.gd")
const REACH := 1.35
const RENEW := 45.0
const SITES := [Vector3(0,0,20), Vector3(0,0,7), Vector3(0,0,-12), Vector3(-19,0,13), Vector3(19,0,-4), Vector3(-9,0,-16)]

class Drop extends Node3D:
	var slot: int
	var ready_at := 0.0
	var waiting := false
	var bonus := false

	func near(foot: Vector3) -> bool:
		var offset := foot - position
		return offset.x * offset.x + offset.z * offset.z <= REACH * REACH

var levels: Array[int] = []
var drops: Array[Drop] = []
var _time := 0.0
var _gear: Gear

func setup(gear: Gear) -> void:
	_gear = gear
	levels.resize(Arsenal.ITEMS.size())
	levels.fill(-1)
	for i in SITES.size():
		var slot := i + SITES.size() if i >= 3 and randf() < 0.5 else i
		var drop := _place(slot, SITES[i])
		var alternate := gear.pickup((slot + SITES.size()) % levels.size())
		alternate.hide()
		drop.add_child(alternate)

func _place(slot: int, point: Vector3) -> Drop:
	var drop := Drop.new()
	drop.slot = slot
	drop.position = Vector3(point.x, 1.05, point.z)
	drop.add_child(_gear.pickup(slot))
	add_child(drop)
	drops.append(drop)
	return drop

func spoils(slot: int, point: Vector3, foot: Vector3, roll: float) -> bool:
	if roll >= 0.12 or levels[slot] == 7:
		return false
	var drop := _place(slot, point)
	drop.bonus = true
	drop.waiting = drop.near(foot)
	return true

func advance(delta: float, foot: Vector3) -> int:
	_time += delta
	for drop in drops:
		if _time < drop.ready_at:
			continue
		var near := drop.near(foot)
		if drop.waiting and not near:
			drop.waiting = false
			drop.show()
		elif near and not drop.waiting and foot.y < 1.5:
			var slot := drop.slot
			levels[slot] = mini(levels[slot] + 1, 7)
			if drop.bonus:
				drops.erase(drop)
				drop.queue_free()
			else:
				drop.hide()
				drop.waiting = true
				drop.ready_at = _time + RENEW
				drop.slot = (slot + SITES.size()) % levels.size()
				drop.get_child(0).visible = not drop.get_child(0).visible
				drop.get_child(1).visible = not drop.get_child(1).visible
			return slot
		drop.position.y = 1.05 + sin(3 * _time + drop.position.z) * 0.07
		drop.rotation.y = atan2(foot.x - drop.position.x, foot.z - drop.position.z)
	return -1
