extends Node

const CONFIG_PATH := "user://settings.cfg"

# Default to 0.5 (middle of a 0.0 to 1.0 slider)
var volume_linear: float = 0.5
var fullscreen: bool = false

func _ready() -> void:
	load_settings()

func load_settings() -> void:
	var cfg = ConfigFile.new()
	if cfg.load(CONFIG_PATH) == OK:
		volume_linear = cfg.get_value("audio", "volume_linear", 0.5)
		fullscreen = cfg.get_value("display", "fullscreen", false)
	
	apply_volume(volume_linear)
	apply_fullscreen(fullscreen)

func set_volume(value: float) -> void:
	volume_linear = clamp(value, 0.0, 1.0)
	apply_volume(volume_linear)
	save_settings()

func set_fullscreen(enabled: bool) -> void:
	fullscreen = enabled
	apply_fullscreen(fullscreen)
	save_settings()

func apply_volume(linear_value: float) -> void:
	var bus_idx = AudioServer.get_bus_index("Master")
	if linear_value <= 0.001:
		# Mute completely at the bottom of the slider
		AudioServer.set_bus_mute(bus_idx, true)
	else:
		AudioServer.set_bus_mute(bus_idx, false)
		# Converts 0.0-1.0 smoothly to decibels (0.5 ≈ -6dB, 1.0 = 0dB)
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(linear_value))

func apply_fullscreen(enabled: bool) -> void:
	if enabled:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)

func save_settings() -> void:
	var cfg = ConfigFile.new()
	cfg.set_value("audio", "volume_linear", volume_linear)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.save(CONFIG_PATH)
