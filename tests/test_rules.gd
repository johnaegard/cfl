extends SceneTree
## Rules unit tests. Run: godot --headless --path . -s tests/test_rules.gd

const Rules := preload("res://scripts/rules.gd")

var failures := 0


func check(cond: bool, what: String) -> void:
	if cond:
		print("ok   ", what)
	else:
		failures += 1
		printerr("FAIL ", what)


func _initialize() -> void:
	var r = Rules.new()
	r.start_possession(0, 35.0)
	check(r.los == 35.0 and r.line_to_gain == 45.0 and r.down == 1, "HOME starts on own 35, 1st & 10")
	check(r.down_text() == "1st & 10", "down text 1st & 10")

	check(r.spot_ball(39.0, 30.0) == "next_down" and r.down == 2, "4-yard gain is 2nd down")
	check(r.down_text() == "2nd & 6", "down text 2nd & 6")
	check(r.spot_ball(46.0, 30.0) == "first_down" and r.down == 1 and r.line_to_gain == 56.0, "line to gain reached -> first down")

	r.spot_ball(46.0, 30.0)
	r.spot_ball(46.0, 30.0)
	check(r.down == 3, "two no-gains -> 3rd down")
	check(r.spot_ball(48.0, 30.0) == "turnover", "short on 3rd down -> turnover on downs (3-down football)")
	check(r.offense == 1 and r.los == 48.0 and r.line_to_gain == 38.0 and r.down == 1, "AWAY takes over at the spot, attacking left")

	r.start_possession(1, 35.0, 5.0)
	check(r.ball_y == Rules.HASH_MIN, "ball spotted near sideline moves to the hash")

	r.start_possession(0, 105.0)
	check(r.is_goal_to_go() and r.line_to_gain == 110.0 and r.down_text() == "1st & Goal", "goal to go inside the 10")

	r.touchdown()
	check(r.score[0] == 6 and r.offense == 1 and r.los == 75.0, "TD: 6 points, AWAY ball on own 35")
	r.safety()
	check(r.score[0] == 8 and r.offense == 0 and r.los == 35.0, "safety: 2 points to defense, which takes over")

	check(Rules.yard_line_text(35.0) == "HOME 35", "yard line HOME 35")
	check(Rules.yard_line_text(75.0) == "AWAY 35", "yard line AWAY 35")
	check(Rules.yard_line_text(55.0) == "the 55", "centre field is the 55")

	print("%d failure(s)" % failures)
	quit(1 if failures > 0 else 0)
