extends Node2D
## Draws the 110 x 65 Canadian field with 20-yard end zones, plus the line of
## scrimmage, line to gain, and an optional play hint path. Units: yards * YD px.

const YD := 16.0
const Rules := preload("res://scripts/rules.gd")

var los_x := 35.0
var ltg_x := 45.0
var show_ltg := true
var hint_path := PackedVector2Array()
var endzone_colors := [Color(0.5, 0.1, 0.1), Color(0.1, 0.2, 0.5)]
var endzone_names := ["HOME", "AWAY"]


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var white := Color(1, 1, 1, 0.9)

	draw_rect(Rect2(Vector2(-40, -20) * YD, Vector2(190, 105) * YD), Color(0.10, 0.24, 0.10))
	for i in 11:
		var c := Color(0.20, 0.52, 0.20) if i % 2 == 0 else Color(0.18, 0.48, 0.18)
		draw_rect(Rect2(Vector2(i * 10, 0) * YD, Vector2(10, 65) * YD), c)

	# End zones.
	draw_rect(Rect2(Vector2(-20, 0) * YD, Vector2(20, 65) * YD), endzone_colors[0])
	draw_rect(Rect2(Vector2(110, 0) * YD, Vector2(20, 65) * YD), endzone_colors[1])
	_draw_endzone_name(font, endzone_names[0], Vector2(-10, 32.5), -PI / 2)
	_draw_endzone_name(font, endzone_names[1], Vector2(120, 32.5), PI / 2)

	# Boundary and yard lines.
	draw_rect(Rect2(Vector2(-20, 0) * YD, Vector2(150, 65) * YD), white, false, 4.0)
	for x in range(0, 111, 5):
		var w := 5.0 if x == 0 or x == 110 else 2.0
		draw_line(Vector2(x, 0) * YD, Vector2(x, 65) * YD, white, w)

	# Hash marks and sideline ticks every yard.
	for x in range(1, 110):
		if x % 5 == 0:
			continue
		for hy in [Rules.HASH_MIN, Rules.HASH_MAX]:
			draw_line(Vector2(x, hy - 0.5) * YD, Vector2(x, hy + 0.5) * YD, white, 1.5)
		draw_line(Vector2(x, 0) * YD, Vector2(x, 0.8) * YD, white, 1.5)
		draw_line(Vector2(x, 64.2) * YD, Vector2(x, 65) * YD, white, 1.5)

	# Yard numbers: 10..50, 55, 50..10.
	var fs := 36
	for x in range(10, 101, 10) + [55]:
		var txt := str(x if x <= 55 else 110 - x)
		var size := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
		for ny in [12.0, 53.0]:
			var p := Vector2(x, ny) * YD + Vector2(-size.x / 2.0, fs * 0.35)
			draw_string(font, p, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.75))

	# Goal posts stand on the goal lines in Canadian football.
	for gx in [0.0, 110.0]:
		var gold := Color(1.0, 0.85, 0.1)
		draw_line(Vector2(gx, 29.4) * YD, Vector2(gx, 35.6) * YD, gold, 4.0)
		draw_circle(Vector2(gx, 32.5) * YD, 5.0, gold)
		draw_circle(Vector2(gx, 29.4) * YD, 3.5, gold)
		draw_circle(Vector2(gx, 35.6) * YD, 3.5, gold)

	# Scrimmage markers.
	draw_line(Vector2(los_x, 0) * YD, Vector2(los_x, 65) * YD, Color(0.3, 0.6, 1.0, 0.9), 3.0)
	if show_ltg:
		draw_line(Vector2(ltg_x, 0) * YD, Vector2(ltg_x, 65) * YD, Color(1.0, 0.9, 0.1, 0.9), 3.0)

	if hint_path.size() >= 2:
		var px := PackedVector2Array()
		for p in hint_path:
			px.append(p * YD)
		draw_polyline(px, Color(1, 1, 0.3, 0.8), 3.0)
		draw_circle(px[px.size() - 1], 5.0, Color(1, 1, 0.3, 0.8))


func _draw_endzone_name(font: Font, txt: String, at: Vector2, angle: float) -> void:
	var fs := 64
	var size := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs)
	draw_set_transform(at * YD, angle, Vector2.ONE)
	draw_string(font, Vector2(-size.x / 2.0, fs * 0.35), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, Color(1, 1, 1, 0.5))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

