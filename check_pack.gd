extends SceneTree

const Pack = preload("res://vampire_pack.gd")
const Village = preload("res://village.gd")
const DT := 1.0 / 30.0
const EYE := Vector3(0, 1.62, 0)
const TARGET := Vector3(0, 0, 6)

var pack := Pack.new()
var failures := 0
var harm := 0
var kills: Array[int] = []

func _initialize() -> void:
	_run.call_deferred()

func _expect(condition: bool, label: String) -> void:
	if not condition:
		failures += 1
		push_error(label)

func _run() -> void:
	var village := Village.new()
	root.add_child(village)
	var wall := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var panel := BoxShape3D.new()
	panel.size = Vector3(1.6, 4, 0.1)
	shape.shape = panel
	shape.position = Vector3(0, 2, 10)
	wall.add_child(shape)
	village.add_child(wall)
	root.add_child(pack)
	pack.setup(village)
	pack.damage.connect(func(amount: int): harm += amount)
	pack.slain.connect(func(id: int):
		_expect(pack.defeated == id + 1 and not pack.boss, "Śmierć rozstrzygnięta przed sygnałem")
		_expect(pack.last_fall == pack._foes[Pack.MINIONS + id].position, "Miejsce łupu znane już w chwili śmierci")
		kills.append(id))
	_parkour()
	_occupied_landing()
	_weapons()
	_gifts()
	_melee()
	_pressure()
	_duels()
	print("PACK: failed=", failures)
	quit(int(failures != 0))

func _parkour() -> void:
	_expect(not pack.boss and pack.attack(2, 7, TARGET + EYE, Vector3.FORWARD) == 0, "Przed pościgiem nie ma celu")
	pack.advance(DT, TARGET)
	var roof: Vector3 = Village.PERCHES[0][0]
	var landing: Vector3 = Village.PERCHES[0][1]
	_expect(pack.boss.position == roof and roof.y > 2.0, "Pierwszy skok zaczyna się na dachu")
	_expect(pack.attack(2, 7, roof + EYE, Vector3.FORWARD) == 0, "Pojedynek dopiero po lądowaniu")
	var landed := false
	var cleared := false
	var grounded := false
	var previous := roof
	for frame in 100:
		pack.advance(DT, TARGET)
		var p := pack.boss.position
		_expect(previous.distance_to(p) < 1.0, "Ruch bez teleportacji: %s → %s" % [previous, p])
		var step := Vector3.UP * 0.04
		_expect(pack.routes.clear(previous + step, p + step), "Stopy ponad przeszkodą: %s → %s" % [previous, p])
		if not landed and p.y == 0:
			landed = true
			_expect(p.is_equal_approx(landing) and harm == 0, "Lądowanie pod dachem bez obrażeń")
		if landed and previous.z < -2.0 and p.z >= -2.0:
			cleared = absf(p.x) < 3.0 and minf(previous.y, p.y) > 0.85
		if cleared and p.y == 0:
			grounded = p.z > -1.8
			break
		previous = p
	_expect(not pack.routes.clear(Vector3(0, 0.8, -3), Vector3(0, 0.8, -1)), "Mur na trasie ma kolizję")
	_expect(landed and cleared and grounded, "Po skoku z dachu wampir przeskakuje mur i wraca na ziemię")

func _occupied_landing() -> void:
	var foe := pack.boss
	var foot := Vector3(0,0,-1)
	foe.position = Vector3(0,0,-3)
	pack.routes.chase(foot)
	pack._advance_foe(foe, DT, foot)
	_expect(foe.phase == Pack.Phase.VAULT, "Przeskok do gracza przy samym murze")
	for frame in 30:
		pack._advance_foe(foe, DT, foot)
		if foe.phase == Pack.Phase.WINDUP:
			break
	_expect(foe.phase == Pack.Phase.WINDUP and foe.position.distance_to(foot) > 0.6, "Wampir nie rozpoczyna zamachu wewnątrz gracza")
	_expect(pack.attack(0, 0, foot + EYE, foot.direction_to(foe.position)) == 1, "Po przeskoku da się trafić wampira szablą")
	foe.hp = foe.max_hp
	foe.phase = Pack.Phase.CHASE

func _weapons() -> void:
	var foe := pack.boss
	var start := foe.position
	foe.position = Vector3(0, 0, 8.5)
	var eye := Vector3(0, 1.62, 11.5)
	for slot in 12:
		_expect(pack.attack(slot, 7, eye, Vector3.FORWARD) == 0 and foe.hp == foe.max_hp, "Osłona zatrzymuje atak %d" % slot)
	eye = TARGET + EYE
	_expect(pack.attack(0, 7, eye, Vector3.FORWARD) == 0 and pack.attack(1, 7, eye, Vector3.FORWARD) == 0, "Szabla i kusza nie sięgają za plecy")
	_expect(pack.attack(2, 0, eye, Vector3.FORWARD) == 1, "Znak sięga za plecy")
	foe.position = Vector3(0, 0, -1)
	_expect(pack.attack(2, 7, eye, Vector3.FORWARD) == 0, "Granica zasięgu znaku")
	foe.position = Vector3(0, 0, 2)
	_expect(pack.attack(0, 7, eye, Vector3.FORWARD) == 0, "Granica zasięgu szabli")
	foe.position = Vector3(0, 0, 3)
	for slot in 12:
		var last := 0
		for rank in 8:
			foe.hp = foe.max_hp
			var hits := pack.attack(slot, rank, eye, Vector3.FORWARD)
			var loss := foe.max_hp - foe.hp
			_expect(hits == 1 and loss > last, "Siła broni %d na poziomie %d" % [slot, rank])
			last = loss
	foe.hp = foe.max_hp
	foe.position = start
	foe.phase = Pack.Phase.CHASE

func _gifts() -> void:
	var eye := TARGET + EYE
	var foe := pack.boss
	var extra := {
		0: Vector3(2, 0, -0.5), 3: Vector3(0, 0, 2), 4: Vector3(0, 0, -1),
		5: Vector3(2, 0, -5), 6: Vector3(1.8, 0, -5), 7: Vector3(2, 0, -9),
		8: Vector3(0, 0, -4), 9: Vector3(0, 0, 2), 10: Vector3(0, 0, 2), 11: Vector3(2, 0, -2)
	}
	for slot: int in extra:
		foe.hp = foe.max_hp
		foe.position = TARGET + extra[slot]
		_expect(pack.attack(slot, 0, eye, Vector3.FORWARD) == 0, "Cel poza wzorem podstawowym %d" % slot)
		_expect(pack.attack(slot, 1, eye, Vector3.FORWARD) == 1, "Nowe pole rażenia od +1: %d" % slot)
	foe.hp = foe.max_hp
	foe.position = TARGET + Vector3.FORWARD * 2
	var rear := pack._foes[Pack.MINIONS - 1]
	rear.hp = rear.max_hp
	rear.phase = Pack.Phase.CHASE
	rear.position = TARGET + Vector3.FORWARD * 4
	_expect(pack.attack(1, 0, eye, Vector3.FORWARD) == 1 and rear.hp == rear.max_hp and foe.hp < foe.max_hp, "Kusza zatrzymuje się na pierwszym celu")
	_expect(pack.attack(1, 1, eye, Vector3.FORWARD) == 2 and rear.hp == 0, "Kusza +1 przebija cały szereg")
	pack._advance_foe(foe, DT, TARGET)
	pack.attack(2, 0, eye, Vector3.FORWARD)
	_expect(foe.phase == Pack.Phase.WINDUP, "Zwykły znak nie zatrzymuje zamachu")
	pack.attack(2, 1, eye, Vector3.FORWARD)
	var place := foe.position
	pack._advance_foe(foe, 0.1, TARGET)
	_expect(foe.phase == Pack.Phase.STUN and foe.position == place, "Znak +1 przerywa zamach i unieruchamia")
	pack._advance_foe(foe, 0.15, TARGET)
	_expect(foe.phase == Pack.Phase.CHASE, "Po ogłuszeniu wampir ponownie ściga")
	foe.hp = foe.max_hp

func _melee() -> void:
	var foe := pack.boss
	foe.position = TARGET + Vector3.FORWARD * 2.5
	var hit := pack._advance_foe(foe, DT, TARGET)
	_expect(foe.phase == Pack.Phase.WINDUP and hit == 0, "Zamach przed skokiem")
	var dodge := TARGET + Vector3.BACK * 2.0
	for frame in 27:
		hit += pack._advance_foe(foe, DT, dodge)
	_expect(hit == 0 and foe.position.y == 0, "Unik opuszcza miejsce ataku")
	var behind := Vector3(0, 0, 13)
	pack.routes.chase(behind)
	for frame in 60:
		hit = pack._advance_foe(foe, 0.1, behind)
		var p := foe.position
		_expect(absf(p.x) > 0.8 or absf(p.z - 10.0) > 0.05, "Szarża nie przenika osłony")
		if hit > 0:
			break
	_expect(hit > 0 and foe.position.z > 10.0, "Po uniku wampir obiega wysoką ścianę i ponawia atak")

func _minions() -> int:
	var count := 0
	for foe in pack._foes:
		if foe != pack.boss and foe.visible:
			count += 1
	return count

func _pressure() -> void:
	for frame in 360:
		pack.advance(DT, TARGET)
	_expect(_minions() == Pack.MINIONS and _minions() >= 14 and harm > 0, "Wataha rośnie falami i karze bezruch")
	for foe in pack._foes:
		if foe != pack.boss and foe.visible:
			pack.attack(2, 7, foe.position + EYE, Vector3.FORWARD)
			break
	var survivors := _minions()
	pack.advance(0.1, TARGET)
	_expect(survivors < Pack.MINIONS and _minions() == survivors, "Zabity pomocnik nie wraca od razu")
	for frame in 120:
		pack.advance(DT, TARGET)
	_expect(_minions() > survivors and _minions() <= Pack.MINIONS, "Posiłki uzupełniają tylko wolne miejsca")

func _pace() -> float:
	if pack.boss.phase == Pack.Phase.STUN:
		pack._advance_foe(pack.boss, 0.55, TARGET)
	var start := TARGET + Vector3.FORWARD * 5.0
	pack.boss.position = start
	pack._advance_foe(pack.boss, DT, TARGET)
	return start.distance_to(pack.boss.position)

func _duels() -> void:
	var previous := 0
	for id in 10:
		if not pack.boss:
			_expect(false, "Brak przeciwnika %d" % id)
			return
		var foe := pack.boss
		_expect(foe.max_hp > previous and pack.defeated == id, "Kolejny silniejszy przeciwnik %d" % id)
		previous = foe.max_hp
		if id == 9:
			_expect(foe.position == Vector3(0, 4, -35), "Ostatni wampir nad nawą kościoła")
			_expect(pack.attack(2, 7, foe.position + EYE, Vector3.FORWARD) == 0, "Finałowy skok też chroni przed atakiem")
		for frame in 35:
			if foe.phase != Pack.Phase.DIVE:
				break
			pack.advance(DT, TARGET)
		if id == 9:
			_expect(foe.position == Vector3(0, 0, -34), "Ostatni pojedynek zaczyna się w kościele")
		var pace := _pace() if id in [6, 7] else 0.0
		var hp := foe.hp
		pack.attack(2, 7, foe.position + EYE, Vector3.FORWARD)
		_expect((hp - foe.hp < 63) == (id in [4, 5]), "Ochrona rodu %d" % id)
		for strike in 24:
			if not pack.boss:
				break
			if pace > 0 and foe.hp * 2 < foe.max_hp:
				_expect(_pace() > pace, "Ranny przeciwnik %d przyspiesza" % id)
				pace = 0.0
			pack.attack(2, 7, foe.position + EYE, Vector3.FORWARD)
		_expect(not pack.boss and pack.defeated == id + 1 and _minions() == 0, "Koniec walki %d usuwa watahę" % id)
		var before := harm
		_expect(pack.attack(2, 7, foe.position + EYE, Vector3.FORWARD) == 0, "Nie można trafić poległego")
		pack.advance(1.95, TARGET)
		_expect(not pack.boss and harm == before, "Przerwa bez trafień po śmierci")
		pack.advance(0.05, TARGET)
	var final_harm := harm
	pack.advance(8.0, TARGET)
	_expect(kills == [0, 1, 2, 3, 4, 5, 6, 7, 8, 9] and not pack.boss and harm == final_harm, "Zwycięstwo po dziesięciu pojedynkach, bez kolejnej fali")
