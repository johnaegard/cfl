extends Node2D
## Game controller: owns the field, both rosters, the rules state, and the
## select -> presnap -> live -> dead play cycle.
##
## Run with `-- --autoplay` to have the CPU play both sides (for testing).

const YD := 16.0
const Playbook := preload("res://scripts/playbook.gd")
const Rules := preload("res://scripts/rules.gd")
const PlayerScript := preload("res://scripts/player.gd")
const FieldScript := preload("res://scripts/field.gd")
const BallScript := preload("res://scripts/ball.gd")

enum State { SELECT, PRESNAP, LIVE, DEAD }

const TEAM_NAMES := ["HOME", "AWAY"]
const TEAM_COLORS := [Color(0.80, 0.12, 0.15), Color(0.12, 0.30, 0.80)]
const TACKLE_RANGE := 0.95
const DIVE_RANGE := 1.6
const CPU_TACKLE_CHANCE := 0.65
const HANDOFF_RANGE := 1.3

var rules = Rules.new()
var state: State = State.SELECT
var human_team := 0
var autoplay := false

var field
var ball
var camera: Camera2D
var teams := [[], []]
var players: Array = []
var offense_players: Array = []
var defense_players: Array = []
var carrier = null
var human_player = null
var qb = null
var rb = null
var handed_off := false
var off_play: Dictionary = {}
var def_play: Dictionary = {}
var play_time := 0.0
var state_timer := 0.0
var flash_timer := 0.0
var plays_run := 0

var hud_label: Label
var msg_label: Label
var select_center: CenterContainer
var select_box: VBoxContainer


func _ready() -> void:
	randomize()
	autoplay = "--autoplay" in OS.get_cmdline_user_args()
	if autoplay:
		human_team = -1
	_setup_input()

	field = FieldScript.new()
	field.endzone_colors = [TEAM_COLORS[0].darkened(0.4), TEAM_COLORS[1].darkened(0.4)]
	field.endzone_names = TEAM_NAMES
	add_child(field)

	for t in 2:
		for i in Playbook.OFF_FORMATION.size():
			var p = PlayerScript.new()
			p.team = t
			p.color = TEAM_COLORS[t]
			add_child(p)
			teams[t].append(p)
			players.append(p)

	ball = BallScript.new()
	ball.z_index = 10
	add_child(ball)

	camera = Camera2D.new()
	camera.zoom = Vector2(0.9, 0.9)
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 5.0
	camera.limit_left = int(-24 * YD)
	camera.limit_right = int(134 * YD)
	camera.limit_top = int(-6 * YD)
	camera.limit_bottom = int(71 * YD)
	add_child(camera)
	camera.make_current()

	_build_ui()
	rules.start_possession(0, 35.0)
	_enter_select()


func is_live() -> bool:
	return state == State.LIVE


func human_on_offense() -> bool:
	return human_team == rules.offense


func human_on_defense() -> bool:
	return human_team == rules.defense()


# --- Play cycle ------------------------------------------------------------

func _enter_select() -> void:
	state = State.SELECT
	state_timer = 0.0
	_set_carrier(null)
	msg_label.text = ""
	off_play = Playbook.OFFENSE_PLAYS[0]
	def_play = Playbook.DEFENSE_PLAYS[0]
	_line_up()
	field.hint_path = PackedVector2Array()
	field.queue_redraw()
	if human_on_offense():
		_show_play_menu("OFFENSE: call a play", Playbook.OFFENSE_PLAYS)
	elif human_on_defense():
		_show_play_menu("DEFENSE: call a play", Playbook.DEFENSE_PLAYS)
	else:
		_choose_play(0)


func _choose_play(index: int) -> void:
	if state != State.SELECT:
		return
	if human_on_offense():
		off_play = Playbook.OFFENSE_PLAYS[index]
		def_play = Playbook.DEFENSE_PLAYS.pick_random()
	elif human_on_defense():
		def_play = Playbook.DEFENSE_PLAYS[index]
		off_play = Playbook.OFFENSE_PLAYS.pick_random()
	else:
		off_play = Playbook.OFFENSE_PLAYS.pick_random()
		def_play = Playbook.DEFENSE_PLAYS.pick_random()
	select_center.visible = false
	_line_up()
	state = State.PRESNAP
	state_timer = 0.0
	if human_on_offense():
		var hint := PackedVector2Array([rb.pos])
		hint.append_array(PackedVector2Array(rb.path))
		field.hint_path = hint
	field.queue_redraw()


func _line_up() -> void:
	var o: int = rules.offense
	offense_players = teams[o]
	defense_players = teams[1 - o]
	handed_off = false
	for i in offense_players.size():
		var spec: Dictionary = Playbook.OFF_FORMATION[i]
		var p = offense_players[i]
		p.setup(spec["role"], spec["num"], _to_world(spec["pos"]))
		match spec["role"]:
			"qb":
				qb = p
			"rb":
				rb = p
				p.path = _path_to_world(off_play["rb_path"])
			"fb":
				p.path = _path_to_world(off_play.get("fb_path", []))
	for i in defense_players.size():
		var spec: Dictionary = Playbook.DEF_FORMATION[i]
		var p = defense_players[i]
		p.setup(spec["role"], spec["num"], _to_world(spec["pos"]))
		p.react_delay = def_play["react"].get(spec["role"], 0.0)
	human_player = null
	if human_on_offense():
		human_player = rb
	elif human_on_defense():
		human_player = defense_players[Playbook.HUMAN_DEFENDER]
	if human_player != null:
		human_player.human = true
	field.los_x = rules.los
	field.ltg_x = rules.line_to_gain
	field.queue_redraw()


func _to_world(f: Vector2) -> Vector2:
	var d: int = rules.dir()
	var y := clampf(rules.ball_y + d * f.y, 0.5, Rules.FIELD_WIDTH - 0.5)
	return Vector2(rules.los + d * f.x, y)


func _path_to_world(pts: Array) -> Array:
	var out: Array = []
	for p in pts:
		out.append(_to_world(p))
	return out


func _snap() -> void:
	state = State.LIVE
	play_time = 0.0
	_set_carrier(qb)
	msg_label.text = ""
	field.hint_path = PackedVector2Array()
	field.queue_redraw()


func _process(delta: float) -> void:
	match state:
		State.PRESNAP:
			state_timer += delta
			if human_player != null and human_on_defense():
				human_player.think_presnap(self, delta)
				_hold_neutral_zone(human_player)
			if human_on_offense():
				if state_timer > 0.3 and Input.is_action_just_pressed("action"):
					_snap()
			elif state_timer > (0.4 if autoplay else 1.4):
				_snap()
		State.LIVE:
			_update_live(delta)
		State.DEAD:
			state_timer -= delta
			for p in players:
				p.coast(delta)
			if state_timer <= 0.0:
				_enter_select()

	if human_on_defense() and (state == State.PRESNAP or state == State.LIVE):
		if Input.is_action_just_pressed("switch"):
			_switch_defender()
		elif Input.is_action_just_pressed("switch_next"):
			_cycle_defender(1)
		elif Input.is_action_just_pressed("switch_prev"):
			_cycle_defender(-1)

	if flash_timer > 0.0:
		flash_timer -= delta
		if flash_timer <= 0.0 and state == State.LIVE:
			msg_label.text = ""

	_update_ball_and_camera()
	_update_hud()


func _update_live(delta: float) -> void:
	play_time += delta
	for p in players:
		p.think(self, delta)
	_separate()
	if not handed_off and play_time > 0.1 and qb.pos.distance_to(rb.pos) < HANDOFF_RANGE:
		handed_off = true
		_set_carrier(rb)
	if _check_ball_position():
		return
	_check_tackles()


## Returns true if the play ended (touchdown or out of bounds).
func _check_ball_position() -> bool:
	var d: int = rules.dir()
	var p: Vector2 = carrier.pos
	var in_bounds := p.y >= 0.0 and p.y <= Rules.FIELD_WIDTH
	if in_bounds and (p.x - Rules.opp_goal(rules.offense)) * d >= 0.0:
		_end_play("td")
		return true
	var end_line := Rules.ENDZONE_DEPTH
	if not in_bounds or p.x < -end_line or p.x > Rules.FIELD_LEN + end_line:
		_end_play("out")
		return true
	return false


func _check_tackles() -> void:
	for dfn in defense_players:
		if dfn.engaged != null or dfn.tackle_cooldown > 0.0 or dfn.recover_timer > 0.0:
			continue
		var reach := DIVE_RANGE if dfn.dive_timer > 0.0 else TACKLE_RANGE
		if dfn.pos.distance_to(carrier.pos) > reach:
			continue
		if carrier.juke_timer > 0.0:
			dfn.tackle_cooldown = 0.7
			_flash("JUKE!")
			continue
		var chance := 1.0 if (dfn.human or carrier.role == "qb") else CPU_TACKLE_CHANCE
		if randf() < chance:
			_end_play("tackle", dfn)
			return
		dfn.tackle_cooldown = 0.6
		_flash("BROKEN TACKLE!")


func _end_play(kind: String, tackler = null) -> void:
	state = State.DEAD
	state_timer = 0.6 if autoplay else 2.2
	var o: int = rules.offense
	var d: int = rules.dir()
	var x: float = carrier.pos.x
	var y: float = carrier.pos.y
	var old_los: float = rules.los
	var text := ""
	if kind == "td":
		rules.touchdown()
		text = "TOUCHDOWN %s!" % TEAM_NAMES[o]
	elif (x - Rules.own_goal(o)) * d <= 0.0:
		rules.safety()
		text = "SAFETY! 2 points %s" % TEAM_NAMES[1 - o]
	else:
		var gain := (x - old_los) * d
		var result: String = rules.spot_ball(x, y)
		text = _gain_text(gain)
		if kind == "out":
			text = "Out of bounds. " + text
		if result == "first_down":
			text += "\nFIRST DOWN"
		elif result == "turnover":
			text += "\nTURNOVER ON DOWNS"
	msg_label.text = text
	flash_timer = 0.0
	plays_run += 1
	if autoplay:
		var by: String = "%s@%.1fs%s" % [tackler.role, play_time, "" if handed_off else "(pre-handoff)"] if tackler != null else "-"
		print("[play %d] (%s) %s %s vs %s: %s | %s %d - %s %d | %s, ball on %s" % [
			plays_run, by, TEAM_NAMES[o], off_play["name"], def_play["name"],
			text.replace("\n", " / "), TEAM_NAMES[0], rules.score[0], TEAM_NAMES[1],
			rules.score[1], rules.down_text(), Rules.yard_line_text(rules.los)])


func _gain_text(gain: float) -> String:
	var g := roundi(gain)
	if g > 0:
		return "Gain of %d" % g
	if g < 0:
		return "Loss of %d" % -g
	return "No gain"


func _flash(text: String) -> void:
	msg_label.text = text
	flash_timer = 0.8


# --- Helpers ---------------------------------------------------------------

func _hold_neutral_zone(p) -> void:
	var d: int = rules.dir()
	if (p.pos.x - rules.los) * d < 1.0:
		p.pos.x = rules.los + d * 1.0
	p.pos.y = clampf(p.pos.y, 0.5, Rules.FIELD_WIDTH - 0.5)
	p.position = p.pos * YD


func _switch_defender() -> void:
	var focus: Vector2 = carrier.pos if carrier != null else Vector2(rules.los, rules.ball_y)
	var best = null
	var best_d := INF
	for dfn in defense_players:
		if dfn == human_player:
			continue
		var dist: float = dfn.pos.distance_to(focus)
		if dist < best_d:
			best_d = dist
			best = dfn
	if best == null:
		return
	_control_defender(best)


## Steps through the defenders in formation order (RB forward, LB back), wrapping.
func _cycle_defender(step: int) -> void:
	var n := defense_players.size()
	var i: int = defense_players.find(human_player)
	_control_defender(defense_players[posmod(i + step, n)])


func _control_defender(p) -> void:
	human_player.human = false
	human_player.queue_redraw()
	human_player = p
	human_player.human = true
	human_player.queue_redraw()


func _separate() -> void:
	var n := players.size()
	for i in n:
		var a = players[i]
		for j in range(i + 1, n):
			var b = players[j]
			# The ball carrier and defenders must be able to meet (tackles).
			if (a == carrier and b.team != a.team) or (b == carrier and a.team != b.team):
				continue
			if a.engaged == b:
				continue
			var diff: Vector2 = b.pos - a.pos
			var dist := diff.length()
			if dist < 1.0 and dist > 0.001:
				var push := diff / dist * (1.0 - dist) * 0.5
				a.pos -= push
				b.pos += push


func _set_carrier(p) -> void:
	if carrier != null:
		carrier.set_has_ball(false)
	carrier = p
	if carrier != null:
		carrier.set_has_ball(true)


func _update_ball_and_camera() -> void:
	var bp: Vector2
	if carrier != null and (state == State.LIVE or state == State.DEAD):
		bp = carrier.pos + Vector2(rules.dir() * 0.35, 0.25)
		carrier.queue_redraw()  # keep the halo pulsing while he stands still
	else:
		bp = Vector2(rules.los, rules.ball_y)
	ball.position = bp * YD
	camera.position = bp * YD


func _update_hud() -> void:
	var o: int = rules.offense
	var you := ""
	if human_on_offense():
		you = "You: OFFENSE"
	elif human_on_defense():
		you = "You: DEFENSE"
	hud_label.text = "%s %d    %s %d        %s  |  Ball on %s  |  %s ball        %s" % [
		TEAM_NAMES[0], rules.score[0], TEAM_NAMES[1], rules.score[1],
		rules.down_text(), Rules.yard_line_text(rules.los), TEAM_NAMES[o], you]


# --- UI and input ----------------------------------------------------------

func _build_ui() -> void:
	var ui := CanvasLayer.new()
	add_child(ui)

	var bar := ColorRect.new()
	bar.color = Color(0, 0, 0, 0.7)
	bar.anchor_right = 1.0
	bar.offset_bottom = 36.0
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(bar)

	hud_label = Label.new()
	hud_label.anchor_right = 1.0
	hud_label.offset_bottom = 36.0
	hud_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hud_label.add_theme_font_size_override("font_size", 18)
	ui.add_child(hud_label)

	msg_label = Label.new()
	msg_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	msg_label.offset_bottom = -260.0
	msg_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	msg_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	msg_label.add_theme_font_size_override("font_size", 40)
	msg_label.add_theme_constant_override("outline_size", 10)
	msg_label.add_theme_color_override("font_outline_color", Color.BLACK)
	msg_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(msg_label)

	var help := Label.new()
	help.anchor_top = 1.0
	help.anchor_bottom = 1.0
	help.anchor_right = 1.0
	help.offset_top = -28.0
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_font_size_override("font_size", 14)
	help.add_theme_constant_override("outline_size", 4)
	help.add_theme_color_override("font_outline_color", Color.BLACK)
	help.text = "Move: WASD/arrows   Sprint: Shift / RT   Action: Space / A (snap / juke / dive tackle / mash to shed)   Switch defender: Q / X (nearest), LB / RB (cycle)"
	if not OS.has_feature("web"):
		help.text += "   Quit: Esc"
	ui.add_child(help)

	select_center = CenterContainer.new()
	select_center.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(select_center)
	var panel := PanelContainer.new()
	select_center.add_child(panel)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	panel.add_child(margin)
	select_box = VBoxContainer.new()
	select_box.add_theme_constant_override("separation", 8)
	margin.add_child(select_box)


func _show_play_menu(title: String, plays: Array) -> void:
	for c in select_box.get_children():
		c.queue_free()
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 24)
	select_box.add_child(t)
	var sub := Label.new()
	sub.text = "%s on %s" % [rules.down_text(), Rules.yard_line_text(rules.los)]
	select_box.add_child(sub)
	for i in plays.size():
		var b := Button.new()
		b.text = "%d.  %s: %s" % [i + 1, plays[i]["name"], plays[i]["desc"]]
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.custom_minimum_size = Vector2(480, 40)
		b.pressed.connect(_choose_play.bind(i))
		select_box.add_child(b)
		if i == 0:
			b.call_deferred("grab_focus")
	select_center.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	if event.keycode == KEY_ESCAPE and not OS.has_feature("web"):
		get_tree().quit()
		return
	if state == State.SELECT:
		var plays: Array = Playbook.OFFENSE_PLAYS if human_on_offense() else Playbook.DEFENSE_PLAYS
		var idx: int = event.keycode - KEY_1
		if idx >= 0 and idx < plays.size():
			_choose_play(idx)


func _setup_input() -> void:
	_add_action("move_left", [KEY_A, KEY_LEFT], [[JOY_AXIS_LEFT_X, -1.0]], [JOY_BUTTON_DPAD_LEFT])
	_add_action("move_right", [KEY_D, KEY_RIGHT], [[JOY_AXIS_LEFT_X, 1.0]], [JOY_BUTTON_DPAD_RIGHT])
	_add_action("move_up", [KEY_W, KEY_UP], [[JOY_AXIS_LEFT_Y, -1.0]], [JOY_BUTTON_DPAD_UP])
	_add_action("move_down", [KEY_S, KEY_DOWN], [[JOY_AXIS_LEFT_Y, 1.0]], [JOY_BUTTON_DPAD_DOWN])
	_add_action("action", [KEY_SPACE], [], [JOY_BUTTON_A])
	_add_action("sprint", [KEY_SHIFT], [[JOY_AXIS_TRIGGER_RIGHT, 1.0]], [])
	_add_action("switch", [KEY_Q, KEY_TAB], [], [JOY_BUTTON_X])
	_add_action("switch_next", [], [], [JOY_BUTTON_RIGHT_SHOULDER])
	_add_action("switch_prev", [], [], [JOY_BUTTON_LEFT_SHOULDER])
	# Godot's default ui_accept has no gamepad button, so the play menu
	# could be navigated with the D-pad but not confirmed.
	var accept := InputEventJoypadButton.new()
	accept.button_index = JOY_BUTTON_A
	if not InputMap.action_has_event("ui_accept", accept):
		InputMap.action_add_event("ui_accept", accept)


func _add_action(action: String, keys: Array, axes: Array, buttons: Array) -> void:
	if InputMap.has_action(action):
		return
	InputMap.add_action(action, 0.25)
	for k in keys:
		var e := InputEventKey.new()
		e.physical_keycode = k
		InputMap.action_add_event(action, e)
	for a in axes:
		var e := InputEventJoypadMotion.new()
		e.axis = a[0]
		e.axis_value = a[1]
		InputMap.action_add_event(action, e)
	for b in buttons:
		var e := InputEventJoypadButton.new()
		e.button_index = b
		InputMap.action_add_event(action, e)
