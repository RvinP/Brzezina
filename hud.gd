extends Control

const INK := Color(0.026, 0.044, 0.052, 0.91)
const TEXT := Color("f4f1de")
const DIM := Color("b9c9c4")
const GOLD := Color("ffcc59")
const MINT := Color("9af3da")
const RED := Color("ff8868")
var game
var font := ThemeDB.fallback_font
var heavy := FontVariation.new()

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	heavy.base_font = font
	heavy.variation_embolden = 1.15

func _text(value: String, x: float, y: float, size := 18, color := TEXT, bold := false) -> void:
	var face: Font = heavy if bold else font
	draw_string(face, Vector2(x+1,y+2), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0,0,0,0.64))
	draw_string(face, Vector2(x,y), value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)

func _center(value: String, y: float, size := 18, color := TEXT) -> void:
	var width := font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	_text(value, (1280-width)/2, y, size, color)

func _panel(rect: Rect2, color := INK) -> void:
	draw_rect(rect, color)

func _sight(recoil: float, notice_top := 146) -> void:
	var center := Vector2(640, 360)
	var mark := MINT if game.hit_time > 0 else TEXT
	for axis in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var unit: Vector2 = axis.rotated(PI/4) if game.hit_time > 0 else axis
		var start: Vector2 = center + unit * (5 + recoil * 8)
		draw_line(start, start + unit*8, INK, 4, true)
		draw_line(start, start + unit*8, mark, 2, true)
	if game.message_time > 0:
		var message_width := font.get_string_size(game.message,HORIZONTAL_ALIGNMENT_LEFT,-1,23).x + 38
		_panel(Rect2(640-message_width/2,notice_top,message_width,49))
		_center(game.message, notice_top+34, 23, GOLD)

