extends "res://hud.gd"

const House = preload("res://bloodlines.gd")
const Curse = preload("res://malediction.gd")
const Keys = preload("res://bindings.gd")
const Arsenal = preload("res://arsenal.gd")
const SHORTCUTS := "1234567890-="
const SOOT := Color("100d13")
const VELLUM := Color("fff1d6")
const BRASS := Color("eac387")
const ROSE := Color("ff9182")
const PEWTER := Color("cdc3bf")
var serif := SystemFont.new()
var wordmark := FontVariation.new()

func _ready() -> void:
	super()
	serif.font_names = PackedStringArray(["Palatino", "Palatino Linotype", "Georgia", "Liberation Serif", "DejaVu Serif", "Times New Roman"])
	wordmark.base_font = serif
	wordmark.spacing_glyph = 5

func _draw() -> void:
	match game.state:
		"play": _play()
		"title": _cover()
		_: _result()

func _inscription(value: String, x: float, y: float, pixels: int, color := VELLUM, face: Font = serif) -> void:
	var width := face.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels).x
	var origin := Vector2(roundf(x - width/2), y)
	draw_string_outline(face, origin, value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, 3, Color(SOOT,0.64))
	draw_string(face, origin, value, HORIZONTAL_ALIGNMENT_LEFT, -1, pixels, color)

func _shade(origin: Vector2, edge: Vector2, depth: Vector2, color: Color) -> void:
	var clear := Color(color,0)
	draw_polygon(PackedVector2Array([origin,origin+edge,origin+edge+depth,origin+depth]), PackedColorArray([color,color,clear,clear]))

func _houses(x: float, y: float) -> void:
	for family: int in House.NAMES.size():
		var offset := family - 2
		var hub := Vector2(x + 94*offset, y + 10*offset*offset)
		var tint: Color = House.COLORS[family]
		for side: int in [-1,1]:
			var stem := Vector2(side,1)
			var arch := PackedVector2Array()
			for point: Vector2 in [Vector2(0,-62),Vector2(4,-49),Vector2(26,-32),Vector2(34,-17),Vector2(34,12),Vector2(27,25),Vector2(0,43)]:
				arch.append(hub + stem*point)
			draw_polyline(arch, Color(BRASS,0.72), 1.4, true)
			draw_line(hub + stem*Vector2(33,-18), hub + stem*Vector2(42,-40), BRASS, 1.3, true)
			draw_line(hub + stem*Vector2(27,25), hub + stem*Vector2(38,28), BRASS, 1.3, true)
		draw_line(hub + Vector2(0,43), hub + Vector2(0,55), BRASS, 1.5, true)
		draw_circle(hub + Vector2(0,49), 3, tint, true, -1, true)
		House.crest(self, family, hub, 25.0, tint.lerp(VELLUM,0.22))

func _cover() -> void:
	if game.book_open:
		_book()
		return
	var shade := Color(SOOT,0.94)
	_panel(Rect2(0,0,350,720), shade)
	_shade(Vector2(350,0), Vector2(0,720), Vector2(480,0), shade)
	_houses(304,118)
	var width := wordmark.get_string_size("BRZEZINA", HORIZONTAL_ALIGNMENT_LEFT, -1, 90).x
	_inscription("BRZEZINA",304,304,mini(90,floori(90*514/width)),VELLUM,wordmark)
	for side: int in [-1,1]:
		draw_line(Vector2(304 + 12*side,332), Vector2(304 + 209*side,332), Color(BRASS,0.62), 1.0, true)
	draw_colored_polygon(PackedVector2Array([Vector2(304,324),Vector2(309,332),Vector2(304,346),Vector2(299,332)]), ROSE)
	_inscription("Pięć rodów włada tą wsią.",304,386,28)
	_inscription("Zgładź dziesięciu wampirzych władców.",304,419,23)
	_inscription("Rozpocznij łowy",304,531,37,BRASS)
	_text("Naciśnij Enter lub kliknij",191,565,18)
	_inscription("R   Księga rodów          Esc   Wyjście",304,672,17,PEWTER,font)

func _book() -> void:
	_panel(Rect2(0,0,1280,720),Color(SOOT,0.94))
	_inscription("Księga rodów",640,70,43,VELLUM,wordmark)
	for family in House.NAMES.size():
		var y := 111 + family*106
		var tint: Color = House.COLORS[family]
		draw_line(Vector2(82,y-13),Vector2(1198,y-13),Color(BRASS,0.36),1,true)
		var center := Vector2(138,y+39)
		draw_arc(center,37,0,TAU,48,Color(tint,0.47),1.2,true)
		House.crest(self,family,center,29,tint)
		var id := family*2
		_inscription(House.NAMES[family],307,y+33,26,tint)
		_inscription(House.GIFTS[family],307,y+62,16,BRASS,font)
		_text("%s   /   %s" % [Curse.NAMES[id],Curse.NAMES[id+1]],457,y+17,18,VELLUM,true)
		var story: String = House.HISTORY[family]
		var width := serif.get_string_size(story,HORIZONTAL_ALIGNMENT_LEFT,-1,19).x
		draw_string(serif,Vector2(457,y+44),story,HORIZONTAL_ALIGNMENT_LEFT,-1,mini(19,floori(19*735/width)),PEWTER)
		_text("%s   /   %s" % [Curse.tooltip(id),Curse.tooltip(id+1)],457,y+70,16,BRASS)
	_center("R   lub   Esc     Wróć do menu",680,18,BRASS)

func _play() -> void:
	_shade(Vector2.ZERO, Vector2(1280,0), Vector2(0,145), SOOT)
	_shade(Vector2(0,720), Vector2(1280,0), Vector2(0,-138), SOOT)
	if game.hurt > 0:
		var blood := Color(0.82,0.04,0.07,game.hurt)
		for side: int in [0,1]:
			_shade(Vector2(1280*side,0), Vector2(0,720), Vector2(120*(1-2*side),0), blood)
	_sight(game.swing*0.4,486)
	if not game.landed:
		_inscription("Spadasz bez broni",640,46,32)
		_center("Po wylądowaniu masz %d s na zdobycie broni." % game.GRACE,80,18)
	elif game.elapsed < game.GRACE:
		_grace()
	else:
		_text("Pokonani   %d / %d" % [game.pack.defeated,Curse.NAMES.size()],1064,48,19,VELLUM)
		_text("Zombie   %d" % game.horde.living,1064,75,17,PEWTER)
		if game.pack.boss:
			_duel(game.pack.defeated)
		elif game.pack.defeated == Curse.NAMES.size()-1:
			var door: Vector3 = game.Village.PORTAL + Vector3.UP*1.6
			_inscription("Wejdź do kościoła" if game.breached else "Wyłam wrota kościoła",640,44,31,BRASS)
			if not game.breached:
				_center("Podejdź i uderz bronią   /   LPM   ·   %d m" % ceili(game.camera.global_position.distance_to(door)),79,18)
				_bearing(door)
		else:
			_inscription("Nadciąga kolejny władca",640,50,31,BRASS)
	_condition()
	_inventory()

func _grace() -> void:
	var left := ceili(game.GRACE - game.elapsed)
	_inscription("Do polowania: %d s" % left,640,45,32,ROSE if left <= 3 else BRASS)
	var empty: bool = game.drops.levels[game.slot] < 0
	_center("Podbiegnij do broni, żeby ją podnieść." if empty else "Kolejne sztuki tej samej broni wzmacniają ją aż do +7.",79,18)
	_center("%s   ruch       Shift   bieg       Spacja   skok       %s   unik       Rolka   broń       LPM   atak       Esc   pauza" % [Keys.movement(), Keys.label(KEY_Q)],610,17)

func _bar(x: float, y: float, width: float, fraction: float, color: Color) -> void:
	_panel(Rect2(x-2,y-2,width+4,10), SOOT)
	_panel(Rect2(x,y,width,6), Color("534345"))
	_panel(Rect2(x,y,width*fraction,6), color)
	_panel(Rect2(x,y,width*fraction,1), Color(VELLUM,0.64))

func _duel(id: int) -> void:
	var family: int = House.of(id)
	var tint: Color = House.COLORS[family]
	House.crest(self, family, Vector2(64,49), 28.0, tint.lerp(VELLUM,0.22))
	_text(House.NAMES[family],108,43,21,tint.lerp(VELLUM,0.55),true)
	_text(House.GIFTS[family],108,71,17,VELLUM)
	_inscription(Curse.NAMES[id],640,39,30)
	var boss = game.pack.boss
	_bar(452,52,376,float(boss.hp)/boss.max_hp,Curse.TINTS[id])
	_center(Curse.tooltip(id),85,18)
	_bearing(boss.position + Vector3.UP*1.25)

func _bearing(target: Vector3) -> void:
	if game.camera.is_position_in_frustum(target):
		return
	var local: Vector3 = game.camera.to_local(target)
	var behind: bool = game.player.to_local(target).z > 0
	var axis := Vector2.RIGHT if local.x >= 0 else Vector2.LEFT
	var label := "W prawo" if local.x >= 0 else "W lewo"
	if behind:
		label = "Za tobą"
	elif absf(local.y)*16 > absf(local.x)*9:
		axis = Vector2.UP if local.y > 0 else Vector2.DOWN
		label = "Wyżej" if local.y > 0 else "Niżej"
	var tip := Vector2(640,360) + axis*Vector2(610,240)
	for side: int in [-1,1]:
		var tail := tip - axis.rotated(side*0.55)*23
		draw_line(tip,tail,SOOT,7,true)
		draw_line(tip,tail,BRASS,3,true)
	var caption := tip - axis*Vector2(104,40)
	_inscription("%s   %d m" % [label,ceili(local.length())],caption.x,caption.y+6,18,VELLUM,font)

func _condition() -> void:
	var life: int = game.life
	_text("Życie   %d" % life,40,663,20,ROSE if life <= 35 else VELLUM,true)
	_bar(40,676,184,life/100.0,Color("e34753"))
	var ready_in: float = game.evade_wait
	var dodge := Keys.label(KEY_Q) + "   Unik"
	if ready_in > 0:
		dodge += "   %.1f s" % ready_in
	_text(dodge,262,663,18,PEWTER if ready_in > 0 else BRASS)
	_bar(262,676,140,1.0 - ready_in/game.EVADE_COOLDOWN,BRASS)

func _inventory() -> void:
	var armed: bool = game.drops.levels[game.slot] >= 0
	if armed:
		var item: Dictionary = Arsenal.ITEMS[game.slot]
		var rank: int = game.drops.levels[game.slot]
		_text("%s   +%d" % [item.title,rank],460,661,20,item.tint,true)
		_text(item.gift if rank > 0 else "LPM   Atak",460,685,16,PEWTER)
	else:
		_text("Bez broni",460,670,19,ROSE)
	for slot: int in game.drops.levels.size():
		var level: int = game.drops.levels[slot]
		var selected: bool = armed and game.slot == slot
		var tint: Color = Arsenal.ITEMS[slot].tint
		var x := 702 + 46*slot
		_panel(Rect2(x,642,38,47),Color(tint,0.22) if selected else Color(SOOT,0.78))
		_text(SHORTCUTS[slot],x+13,663,18,VELLUM if level >= 0 else Color("958b87"),selected)
		if level >= 0:
			_text("+%d" % level,x+9,683,14,tint)
		if selected:
			_panel(Rect2(x,689,38,3),tint)

func _result() -> void:
	_panel(Rect2(0,0,1280,720),Color(SOOT,0.83))
	_houses(640,108)
	var paused: bool = game.state == "pause"
	var won: bool = game.state == "won"
	var heading := "Brzezina ocalała" if won else "Dopadli cię"
	_inscription("Pauza" if paused else heading,640,291,60,ROSE if game.state == "lost" else VELLUM)
	var defeated: int = game.pack.defeated
	_center("Pokonani władcy   %d / %d          Czas   %d:%02d" % [defeated,Curse.NAMES.size(),floori(game.elapsed/60.0),floori(game.elapsed)%60],345,21,BRASS)
	if won:
		_inscription("Pięć rodów straciło władzę nad wsią.",640,438,28)
	elif game.pack.boss:
		var family: int = House.of(defeated)
		_inscription("%s   ·   %s" % [Curse.NAMES[defeated],House.NAMES[family]],640,407,27)
		_center("%s     ·     %s" % [Curse.tooltip(defeated),House.GIFTS[family]],443,19)
	else:
		_center("Zbieraj broń w biegu. Każda kolejna sztuka wzmacnia ją aż do +7.",421,19)
	if paused:
		_center("%s   ruch       Shift   bieg       Spacja   skok       %s   unik w kierunku ruchu" % [Keys.movement(),Keys.label(KEY_Q)],505,18,PEWTER)
		_center("Rolka lub 1–9, 0, -, =   wybór broni       LPM   przytrzymaj, żeby atakować",538,18,PEWTER)
		_center("Esc   Wznów grę            M   Menu główne",620,22,BRASS)
	else:
		var action := "Zagraj jeszcze raz" if won else "Spróbuj ponownie"
		_center("Enter   %s            M   Menu główne" % action,555,22,BRASS)
