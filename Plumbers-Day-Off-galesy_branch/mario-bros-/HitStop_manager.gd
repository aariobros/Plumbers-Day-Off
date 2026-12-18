extends Node


# Called when the node enters the scene tree for the first time.
func hit_stop_short():
	print("stopper")
	Engine.time_scale = 0.3
	await get_tree().create_timer(0.1, true, false, true).timeout
	Engine.time_scale = 1
