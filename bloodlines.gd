extends RefCounted

enum { VEIL, FORGE, BRIAR, HUNT, VEIN }
const NAMES := ["Dwór Popiołu", "Złomirzy", "Drutowici", "Dziki Dwór", "Krwioprzęd"]
const COLORS := [Color("cfabec"), Color("f4bc67"), Color("77d6b1"), Color("f0d998"), Color("ff625e")]
const GIFTS := ["Miraż • błękit nie rani", "Zgniot • silniejsze ciosy", "Pancerz do połowy zdrowia", "Ranni przyspieszają", "Leczą się twoją krwią"]
const HISTORY := [
	"Płaczki handlowały pamięcią. Dziś cała wieś pamięta tę samą, cudzą śmierć.",
	"Odlewali dzwony z kajdan. Kiedy zabrakło żelaza, sięgnęli po kości.",
	"Zaszyli serca w cierniu. Im głębiej wrosła miedź, tym trudniej było ich zranić.",
	"Pierwszą skórę porzucają w lesie. Następną zrzucą, gdy poczują własną krew.",
	"Wypili słońce ze studni. Ostatnie dwie nici świtu prowadzą do ich gardeł."
]
const MARKS := [
	[Vector2(0,-8),Vector2(-2,-4),Vector2(-8,0),Vector2(-3,4),Vector2(3,4),Vector2(8,0),Vector2(2,-4),Vector2(0,-8),Vector2(0,1),Vector2(-2,-1),Vector2(0,-3),Vector2(2,-1),Vector2(0,1),Vector2(0,8)],
	[Vector2(-7,-6),Vector2(7,-6),Vector2(5,-2),Vector2(-5,-2),Vector2(-7,-6),Vector2(-2,-2),Vector2(-2,3),Vector2(-5,6),Vector2(5,6),Vector2(2,3),Vector2(2,-2),Vector2(7,-6)],
	[Vector2(0,-9),Vector2(5,-2),Vector2(0,8),Vector2(-5,-2),Vector2(0,-9),Vector2(0,4),Vector2(-7,-5),Vector2(-5,2),Vector2(0,5),Vector2(5,2),Vector2(7,-5),Vector2(0,4)],
	[Vector2(-8,-5),Vector2(-6,0),Vector2(-3,1),Vector2(-4,-7),Vector2(-2,-2),Vector2(0,0),Vector2(2,-2),Vector2(4,-7),Vector2(3,1),Vector2(6,0),Vector2(8,-5),Vector2(6,1),Vector2(0,8),Vector2(-6,1),Vector2(-8,-5)],
	[Vector2(0,-9),Vector2(-5,1),Vector2(-4,5),Vector2(0,8),Vector2(4,5),Vector2(5,1),Vector2(0,-9),Vector2(0,4),Vector2(-7,-3),Vector2(0,0),Vector2(7,-3),Vector2(0,4)]
]

static func of(id: int) -> int:
	return id >> 1

static func crest(canvas: CanvasItem, family: int, center: Vector2, radius: float, color: Color) -> void:
	canvas.draw_set_transform(center, 0, Vector2.ONE * radius / 10.0)
	canvas.draw_polyline(MARKS[family], color, 0.94, true)
	canvas.draw_set_transform(Vector2.ZERO)

static func after_ward(id: int, hp: int, maximum: int, damage: int) -> int:
	if of(id) != BRIAR or hp * 2 <= maximum:
		return damage
	return ceili(damage * (0.8 if id % 2 == 0 else 0.65))

static func haste(id: int, hp: int, maximum: int) -> float:
	if of(id) != HUNT or hp * 2 > maximum:
		return 1.0
	return 1.28 if id % 2 == 0 else 1.45

static func impact(id: int, damage: int) -> int:
	if of(id) != FORGE:
		return damage
	return damage + (4 if id % 2 == 0 else 7)

static func siphon(id: int, dealt: int) -> int:
	if of(id) != VEIN:
		return 0
	return ceili(dealt * (0.5 if id % 2 == 0 else 0.85))
