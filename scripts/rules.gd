extends RefCounted
## Canadian-rules game state: score, possession, downs, and ball spot.
##
## World x is in yards along the field. HOME's goal line is x = 0 and HOME
## attacks toward +x; AWAY's goal line is x = 110 and AWAY attacks toward -x.
## End zones are 20 yards deep (x in [-20, 0] and [110, 130]).
## World y is yards across the field, 0..65.

const FIELD_LEN := 110.0
const FIELD_WIDTH := 65.0
const ENDZONE_DEPTH := 20.0
const HASH_MIN := 24.0  # hash marks sit 24 yards in from each sideline
const HASH_MAX := 41.0
const MAX_DOWNS := 3
const TOUCHDOWN_POINTS := 6
const SAFETY_POINTS := 2

var score := [0, 0]
var offense := 0
var down := 1
var los := 35.0
var line_to_gain := 45.0
var ball_y := 32.5


static func attack_dir(team: int) -> int:
	return 1 if team == 0 else -1


static func own_goal(team: int) -> float:
	return 0.0 if team == 0 else FIELD_LEN


static func opp_goal(team: int) -> float:
	return own_goal(1 - team)


static func yard_line_text(x: float) -> String:
	var yl := roundi(x)
	if yl == 55:
		return "the 55"
	if yl < 55:
		return "HOME %d" % yl
	return "AWAY %d" % (110 - yl)


func defense() -> int:
	return 1 - offense


func dir() -> int:
	return attack_dir(offense)


func start_possession(team: int, yards_from_own_goal: float, y := 32.5) -> void:
	offense = team
	down = 1
	los = own_goal(team) + attack_dir(team) * clampf(yards_from_own_goal, 1.0, FIELD_LEN - 1.0)
	ball_y = clampf(y, HASH_MIN, HASH_MAX)
	_set_line_to_gain()


func distance() -> float:
	return (line_to_gain - los) * dir()


func is_goal_to_go() -> bool:
	return is_equal_approx(line_to_gain, opp_goal(offense))


func down_text() -> String:
	var names := ["1st", "2nd", "3rd"]
	var n: String = names[clampi(down - 1, 0, names.size() - 1)]
	if is_goal_to_go():
		return "%s & Goal" % n
	if distance() < 1.0:
		return "%s & Inches" % n
	return "%s & %d" % [n, roundi(distance())]


## Spot the ball after a play that ended in the field of play.
## Returns "first_down", "next_down", or "turnover" (on downs).
func spot_ball(x: float, y: float) -> String:
	x = clampf(x, 1.0, FIELD_LEN - 1.0)
	var made := (x - line_to_gain) * dir() >= -0.001
	los = x
	ball_y = clampf(y, HASH_MIN, HASH_MAX)
	if made:
		down = 1
		_set_line_to_gain()
		return "first_down"
	down += 1
	if down > MAX_DOWNS:
		var new_off := defense()
		start_possession(new_off, (x - own_goal(new_off)) * attack_dir(new_off), y)
		return "turnover"
	return "next_down"


## Offense scores a touchdown. The other team takes over at its own 35
## (stand-in for the kickoff until kicking is implemented).
func touchdown() -> void:
	score[offense] += TOUCHDOWN_POINTS
	start_possession(defense(), 35.0)


## Ball carrier downed in his own end zone: two points to the defense, which
## then takes over at its own 35 (stand-in for the post-safety options).
func safety() -> void:
	var scorer := defense()
	score[scorer] += SAFETY_POINTS
	start_possession(scorer, 35.0)


func _set_line_to_gain() -> void:
	line_to_gain = los + dir() * 10.0
	var g := opp_goal(offense)
	if (line_to_gain - g) * dir() > 0.0:
		line_to_gain = g
