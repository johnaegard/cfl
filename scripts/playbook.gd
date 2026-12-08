extends RefCounted
## Formations and plays, as data.
##
## Coordinates are yards relative to the ball at the snap, from the
## offense's point of view: x is downfield (negative = offense's backfield,
## positive = defense's side), y is lateral (negative = offense's left).
## The defense lines up at x >= 1: the Canadian one-yard neutral zone.

# 12 on offense: 5 linemen, QB, fullback, running back, 2 slotbacks, 2 wide receivers.
const OFF_FORMATION := [
	{"role": "ol", "num": 50, "pos": Vector2(-0.6, 0.0)},
	{"role": "ol", "num": 62, "pos": Vector2(-0.7, -1.4)},
	{"role": "ol", "num": 64, "pos": Vector2(-0.7, 1.4)},
	{"role": "ol", "num": 70, "pos": Vector2(-0.8, -2.8)},
	{"role": "ol", "num": 74, "pos": Vector2(-0.8, 2.8)},
	{"role": "qb", "num": 12, "pos": Vector2(-1.6, 0.0)},
	{"role": "fb", "num": 33, "pos": Vector2(-4.0, 0.0)},
	{"role": "rb", "num": 28, "pos": Vector2(-6.0, 0.0)},
	{"role": "wr", "num": 81, "pos": Vector2(-1.0, -9.0)},
	{"role": "wr", "num": 85, "pos": Vector2(-1.0, 9.0)},
	{"role": "wr", "num": 11, "pos": Vector2(-0.8, -19.0)},
	{"role": "wr", "num": 19, "pos": Vector2(-0.8, 19.0)},
]

# 12 on defense: 4 linemen, 3 linebackers, 2 halfbacks, 2 corners, 1 safety.
const DEF_FORMATION := [
	{"role": "dl", "num": 90, "pos": Vector2(1.0, -1.5)},
	{"role": "dl", "num": 94, "pos": Vector2(1.0, 1.5)},
	{"role": "dl", "num": 97, "pos": Vector2(1.0, -4.2)},
	{"role": "dl", "num": 99, "pos": Vector2(1.0, 4.2)},
	{"role": "lb", "num": 54, "pos": Vector2(4.5, 0.0)},
	{"role": "lb", "num": 44, "pos": Vector2(4.5, -5.0)},
	{"role": "lb", "num": 52, "pos": Vector2(4.5, 5.0)},
	{"role": "hb", "num": 23, "pos": Vector2(6.0, -9.0)},
	{"role": "hb", "num": 26, "pos": Vector2(6.0, 9.0)},
	{"role": "cb", "num": 21, "pos": Vector2(6.5, -19.0)},
	{"role": "cb", "num": 24, "pos": Vector2(6.5, 19.0)},
	{"role": "s", "num": 31, "pos": Vector2(13.0, 0.0)},
]

# Index into DEF_FORMATION of the defender the human starts each play as (MLB).
const HUMAN_DEFENDER := 4

# Run plays. rb_path / fb_path are waypoints; the CPU follows them, and the
# human sees rb_path as a hint before the snap.
const OFFENSE_PLAYS := [
	{
		"name": "Dive", "desc": "Quick hit up the middle",
		"rb_path": [Vector2(-2.2, 0.6), Vector2(4.0, 0.8)],
		"fb_path": [Vector2(0.5, -0.8)],
	},
	{
		"name": "Off Tackle", "desc": "Hit the hole outside the right tackle",
		"rb_path": [Vector2(-2.5, 1.2), Vector2(3.0, 4.0)],
		"fb_path": [Vector2(0.5, 3.0)],
	},
	{
		"name": "Sweep Left", "desc": "Pitch wide, fullback leads",
		"rb_path": [Vector2(-3.5, -2.0), Vector2(-2.0, -10.0), Vector2(4.0, -13.0)],
		"fb_path": [Vector2(-1.5, -6.0), Vector2(2.0, -10.0)],
	},
	{
		"name": "Sweep Right", "desc": "Pitch wide, fullback leads",
		"rb_path": [Vector2(-3.5, 2.0), Vector2(-2.0, 10.0), Vector2(4.0, 13.0)],
		"fb_path": [Vector2(-1.5, 6.0), Vector2(2.0, 10.0)],
	},
]

# Defensive calls. react = seconds each role reads before pursuing.
const DEFENSE_PLAYS := [
	{
		"name": "Base", "desc": "Read, then rally to the ball",
		"react": {"dl": 0.0, "lb": 0.5, "hb": 0.6, "cb": 0.7, "s": 0.6},
	},
	{
		"name": "LB Blitz", "desc": "Linebackers fire at the snap",
		"react": {"dl": 0.0, "lb": 0.0, "hb": 0.5, "cb": 0.6, "s": 0.5},
	},
	{
		"name": "All-Out Blitz", "desc": "Everyone attacks; nobody deep",
		"react": {"dl": 0.0, "lb": 0.0, "hb": 0.0, "cb": 0.0, "s": 0.0},
	},
]
