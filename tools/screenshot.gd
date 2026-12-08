extends SceneTree
## Run the game for a number of frames, save a screenshot, and quit.
## godot --path . -s tools/screenshot.gd -- --frames=240 --out=/tmp/shot.png [--autoplay]

var frames := 0
var target := 240
var out := "user://screenshot.png"


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--frames="):
			target = int(arg.get_slice("=", 1))
		elif arg.begins_with("--out="):
			out = arg.get_slice("=", 1)
	change_scene_to_file("res://scenes/main.tscn")


func _process(_delta: float) -> bool:
	frames += 1
	if frames == target:
		root.get_texture().get_image().save_png(out)
		print("saved ", out)
		quit()
	return false
