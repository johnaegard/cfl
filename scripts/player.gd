extends Node2D
## One player on the field: per-play state plus either human control or a
## small role-based AI. Logic runs in yards; the node is drawn at pos * YD px.

const YD := 16.0
const RADIUS := 0.6

const ROLE_SPEED := {
	"ol": 5.0, "qb": 5.8, "rb": 7.2, "fb": 6.2, "wr": 7.0,
	"dl": 5.6, "lb": 6.4, "hb": 6.9, "cb": 6.9, "s": 6.8,
}
# Base seconds a defender of each role stays tied up once blocked.
const SHED_TIME := {"dl": 2.0, "lb": 1.5, "hb": 1.1, "cb": 1.1, "s": 1.1}
const ENGAGE_RANGE := 1.25
const ENGAGED_SPEED := 0.7
const HUMAN_SHED_TIME := 1.4
const SPRINT_MULT := 1.2
const JUKE_MULT := 1.25
const DIVE_MULT := 1.6

var team := 0
var role := ""
var number := 0
var color := Color.WHITE
var pos := Vector2.ZERO
var vel := Vector2.ZERO
var speed := 6.0
var human := false
var has_ball := false
var path: Array = []
var react_delay := 0.0

var engaged = null       # the player we are locked in a block with
var engage_timer := 0.0  # defender only: time left until he sheds the block
var shed_immunity := 0.0
var block_cooldown := 0.0
var block_target = null
var targeted_by = null
var tackle_cooldown := 0.0
var juke_timer := 0.0
var juke_cooldown := 0.0
var dive_timer := 0.0
var recover_timer := 0.0
var stamina := 1.0


func setup(p_role: String, p_number: int, p_pos: Vector2) -> void:
	role = p_role
	number = p_number
	pos = p_pos
	vel = Vector2.ZERO
	speed = ROLE_SPEED.get(role, 6.0)
	human = false
	set_has_ball(false)
	path = []
	react_delay = 0.0
	engaged = null
	engage_timer = 0.0
	shed_immunity = 0.0
	block_cooldown = 0.0
	block_target = null
	targeted_by = null
	tackle_cooldown = 0.0
	juke_timer = 0.0
	juke_cooldown = 0.0
	dive_timer = 0.0
	recover_timer = 0.0
	stamina = 1.0
	_sync()


func think(game, delta: float) -> void:
	_tick(delta)
	if engaged != null and engaged.engaged != self:
		engaged = null
	if engaged != null:
		_engaged(game, delta)
	elif human:
		_human_control(game, delta)
	elif team == game.rules.offense:
		_offense_ai(game, delta)
	else:
		_defense_ai(game, delta)
	_move(delta)


func think_presnap(game, delta: float) -> void:
	_tick(delta)
	_human_control(game, delta)
	_move(delta)


func coast(delta: float) -> void:
	vel = vel.move_toward(Vector2.ZERO, 18.0 * delta)
	_move(delta)


## Defender breaks free of his blocker.
func shed() -> void:
	if engaged != null:
		engaged.engaged = null
		engaged.block_cooldown = 0.8
		if engaged.block_target == self:
			engaged.block_target = null
	engaged = null
	targeted_by = null
	shed_immunity = 1.0


func _tick(delta: float) -> void:
	shed_immunity = maxf(shed_immunity - delta, 0.0)
	block_cooldown = maxf(block_cooldown - delta, 0.0)
	tackle_cooldown = maxf(tackle_cooldown - delta, 0.0)
	juke_timer = maxf(juke_timer - delta, 0.0)
	juke_cooldown = maxf(juke_cooldown - delta, 0.0)
	recover_timer = maxf(recover_timer - delta, 0.0)
	if dive_timer > 0.0:
		dive_timer -= delta
		if dive_timer <= 0.0:
			dive_timer = 0.0
			recover_timer = 0.6
	stamina = minf(stamina + 0.2 * delta, 1.0)


func _move(delta: float) -> void:
	pos += vel * delta
	_sync()


func _sync() -> void:
	position = pos * YD
	queue_redraw()


func _seek(point: Vector2, spd: float, delta: float, arrive := true, accel := 30.0) -> void:
	var to := point - pos
	var dist := to.length()
	var desired := Vector2.ZERO
	if dist > 0.05:
		var s := minf(spd, dist * 5.0) if arrive else spd
		desired = to / dist * s
	vel = vel.move_toward(desired, accel * delta)


func _follow_path(delta: float) -> bool:
	while not path.is_empty() and pos.distance_to(path[0]) < 0.8:
		path.pop_front()
	if path.is_empty():
		return false
	var wp: Vector2 = path[0]
	_seek(wp, speed, delta, false)
	return true


# --- Human -----------------------------------------------------------------

func _human_control(game, delta: float) -> void:
	if recover_timer > 0.0:
		vel = vel.move_toward(Vector2.ZERO, 30.0 * delta)
		return
	if dive_timer > 0.0:
		return  # committed to the dive
	var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var on_defense: bool = team != game.rules.offense
	if Input.is_action_just_pressed("action"):
		if game.carrier == self and juke_cooldown <= 0.0:
			juke_timer = 0.35
			juke_cooldown = 1.5
		elif on_defense and game.is_live() and game.carrier != null:
			var aim: Vector2 = input if input != Vector2.ZERO else game.carrier.pos - pos
			vel = aim.normalized() * speed * DIVE_MULT
			dive_timer = 0.3
			return
	var spd := speed
	if Input.is_action_pressed("sprint") and input != Vector2.ZERO and stamina > 0.05:
		spd *= SPRINT_MULT
		stamina = maxf(stamina - 0.65 * delta, 0.0)
	if juke_timer > 0.0:
		spd *= JUKE_MULT
	vel = vel.move_toward(input * spd, 40.0 * delta)


# --- Blocks ----------------------------------------------------------------

func _engaged(game, delta: float) -> void:
	var c = game.carrier
	if team != game.rules.offense:
		# Defender: fight toward the ball while the block holds.
		engage_timer -= delta
		if human:
			if Input.is_action_just_pressed("action"):
				engage_timer -= 0.25  # mash to shed
			var input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
			vel = vel.move_toward(input * ENGAGED_SPEED, 20.0 * delta)
		elif c != null:
			_seek(c.pos, ENGAGED_SPEED, delta)
		if engage_timer <= 0.0:
			shed()
	else:
		# Blocker: stay between the defender and the ball, and drive him back.
		var foe = engaged
		var shield := Vector2(-game.rules.dir(), 0)
		if c != null and c.pos.distance_to(foe.pos) > 0.01:
			shield = (c.pos - foe.pos).normalized()
		_seek(foe.pos + shield * 0.95, speed, delta, true, 40.0)
		foe.pos -= shield * 0.5 * delta


func _try_engage(game) -> void:
	if block_cooldown > 0.0 or engaged != null:
		return
	for dfn in game.defense_players:
		if dfn.engaged == null and dfn.shed_immunity <= 0.0 and pos.distance_to(dfn.pos) < ENGAGE_RANGE:
			engaged = dfn
			dfn.engaged = self
			dfn.dive_timer = 0.0
			if dfn.human:
				dfn.engage_timer = HUMAN_SHED_TIME
			else:
				dfn.engage_timer = randf_range(0.7, 1.3) * SHED_TIME.get(dfn.role, 1.0)
			if block_target != null and block_target != dfn and block_target.targeted_by == self:
				block_target.targeted_by = null
			block_target = dfn
			dfn.targeted_by = self
			return


func _pick_target(game, radius: float):
	var best = null
	var best_d := radius
	for dfn in game.defense_players:
		if dfn.engaged != null or dfn.shed_immunity > 0.0:
			continue
		if dfn.targeted_by != null and dfn.targeted_by != self:
			continue
		var d := pos.distance_to(dfn.pos)
		if d < best_d:
			best_d = d
			best = dfn
	return best


func _block(game, delta: float, radius: float) -> void:
	_try_engage(game)
	if engaged != null:
		return
	if block_cooldown > 0.0:
		vel = vel.move_toward(Vector2.ZERO, 20.0 * delta)
		return
	var tgt = block_target
	if tgt != null and (tgt.engaged != null or tgt.shed_immunity > 0.0 or pos.distance_to(tgt.pos) > radius + 3.0):
		if tgt.targeted_by == self:
			tgt.targeted_by = null
		tgt = null
	if tgt == null:
		tgt = _pick_target(game, radius)
		block_target = tgt
		if tgt != null:
			tgt.targeted_by = self
	var c = game.carrier
	if tgt == null:
		# Nobody to hit: lead the ball carrier downfield.
		if c != null and c != self:
			_seek(c.pos + Vector2(game.rules.dir() * 3.0, 0), speed * 0.85, delta)
		else:
			vel = vel.move_toward(Vector2.ZERO, 20.0 * delta)
		return
	var aim: Vector2 = tgt.pos
	if c != null and c.pos.distance_to(tgt.pos) > 0.01:
		aim = tgt.pos + (c.pos - tgt.pos).normalized() * 0.6
	_seek(aim, speed, delta, false)


# --- Offense AI ------------------------------------------------------------

func _offense_ai(game, delta: float) -> void:
	if self == game.carrier:
		_carrier_ai(game, delta)
		return
	match role:
		"qb":
			if not game.handed_off and game.rb != null:
				_seek(game.rb.pos, speed, delta, false)
			else:
				_block(game, delta, 4.0)
		"rb":
			# CPU back before the handoff: run the called path.
			if not _follow_path(delta) and game.qb != null:
				_seek(game.qb.pos, speed, delta, false)
		"fb":
			if _follow_path(delta):
				_try_engage(game)
			else:
				_block(game, delta, 8.0)
		"wr":
			if game.play_time < 0.5:
				_seek(pos + Vector2(game.rules.dir() * 3.0, 0), speed * 0.8, delta, false)
			else:
				_block(game, delta, 12.0)
		_:
			_block(game, delta, 7.5)  # spare linemen climb to the linebackers


func _carrier_ai(game, delta: float) -> void:
	var d: int = game.rules.dir()
	if role == "qb" and game.rb != null:
		_seek(game.rb.pos, speed, delta, false)  # get the ball to the back
		return
	if _follow_path(delta):
		return
	# Open field: head for the goal line, steering away from free defenders.
	var desired := Vector2(d, 0)
	for dfn in game.defense_players:
		if dfn.engaged != null:
			continue
		var off: Vector2 = pos - dfn.pos
		var dist := off.length()
		if dist < 7.0 and (dfn.pos.x - pos.x) * d > -2.0:
			desired += off.normalized() * (1.6 / maxf(dist, 0.6))
	if pos.y < 5.0:
		desired.y += (5.0 - pos.y) * 0.4
	elif pos.y > 60.0:
		desired.y -= (pos.y - 60.0) * 0.4
	if desired.x * d < 0.25:
		desired.x = d * 0.25
	_seek(pos + desired.normalized() * 5.0, speed, delta, false)


# --- Defense AI ------------------------------------------------------------

func _defense_ai(game, delta: float) -> void:
	var c = game.carrier
	if c == null:
		vel = vel.move_toward(Vector2.ZERO, 20.0 * delta)
		return
	if game.play_time < react_delay:
		if role == "lb":
			_seek(Vector2(pos.x, lerpf(pos.y, c.pos.y, 0.5)), 3.0, delta)  # shuffle and read
		else:
			_seek(pos + Vector2(game.rules.dir() * 2.5, 0), 3.0, delta, false)  # backpedal
		return
	var dist: float = pos.distance_to(c.pos)
	var lead := clampf(dist / speed, 0.0, 1.2) * 0.8
	_seek(c.pos + c.vel * lead, speed, delta, false)


# --- Drawing ---------------------------------------------------------------

func set_has_ball(value: bool) -> void:
	has_ball = value
	z_index = 5 if value else 0  # draw the carrier above the pile
	queue_redraw()


func _draw() -> void:
	var r := RADIUS * YD
	var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() * 0.008)
	if has_ball:
		# White halo under the carrier, pulsing so it reads in a crowd.
		# (White, not yellow: yellow is the ring for the human-controlled player.)
		var hr := r + 10.0 + 3.0 * pulse
		draw_circle(Vector2.ZERO, hr, Color(1, 1, 1, 0.25 + 0.15 * pulse))
		draw_arc(Vector2.ZERO, hr, 0.0, TAU, 40, Color.WHITE, 2.5)
	draw_circle(Vector2(2, 3), r, Color(0, 0, 0, 0.25))
	if human:
		draw_arc(Vector2.ZERO, r + 5.0, 0.0, TAU, 32, Color(1, 0.92, 0.2), 3.0)
	draw_circle(Vector2.ZERO, r, color)
	draw_arc(Vector2.ZERO, r, 0.0, TAU, 24, Color(0, 0, 0, 0.8), 1.5)
	if juke_timer > 0.0 or dive_timer > 0.0:
		draw_arc(Vector2.ZERO, r + 2.0, 0.0, TAU, 24, Color.WHITE, 2.0)
	if vel.length_squared() > 0.1:
		draw_circle(vel.normalized() * r * 0.75, 2.5, Color.WHITE)
	draw_string(ThemeDB.fallback_font, Vector2(-r, 4), str(number), HORIZONTAL_ALIGNMENT_CENTER, r * 2.0, 10, Color.WHITE)
	if has_ball:
		# Bouncing arrow overhead.
		var tip := Vector2(0, -r - 16.0 - 6.0 * pulse)
		var arrow := PackedVector2Array([tip, tip + Vector2(-10, -14), tip + Vector2(10, -14)])
		draw_colored_polygon(arrow, Color.WHITE)
		draw_polyline(PackedVector2Array([arrow[0], arrow[1], arrow[2], arrow[0]]), Color(0, 0, 0, 0.9), 2.0)
	if human and stamina < 0.99:
		draw_rect(Rect2(-r, r + 8.0, 2.0 * r, 3.0), Color(0, 0, 0, 0.6))
		draw_rect(Rect2(-r, r + 8.0, 2.0 * r * stamina, 3.0), Color(0.3, 1.0, 0.4))
