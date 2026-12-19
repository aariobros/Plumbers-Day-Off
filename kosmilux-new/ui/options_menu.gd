extends Control

@onready var back_button = $VBoxContainer/Back
@onready var volume_slider = $VBoxContainer/Volume
@onready var fullscreen_checkbox = $VBoxContainer/Fullscreen

@export var fade_duration: float = 0.3

var fade_rect: ColorRect

func _ready() -> void:
	if not back_button or not volume_slider or not fullscreen_checkbox:
		push_error("One or more nodes not found in Options menu!")
		return
		
	# Configure slider for 0% to 100% linear control
	volume_slider.min_value = 0.0
	volume_slider.max_value = 1.0
	volume_slider.step = 0.01
	
	# Sync UI with current loaded settings BEFORE connecting signals
	volume_slider.value = SettingsManager.volume_linear
	fullscreen_checkbox.button_pressed = SettingsManager.fullscreen
	
	# Connect signals
	back_button.pressed.connect(_on_back_pressed)
	volume_slider.value_changed.connect(_on_volume_changed)
	fullscreen_checkbox.toggled.connect(_on_fullscreen_toggled)
	
	# Initialize and play the fade-in transition
	_setup_fade_overlay()
	_fade_in()

func _setup_fade_overlay() -> void:
	fade_rect = ColorRect.new()
	fade_rect.color = Color.BLACK
	fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Ignore mouse clicks so buttons remain clickable after fading
	fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade_rect)

func _fade_in() -> void:
	fade_rect.modulate.a = 1.0
	var tween = create_tween()
	tween.tween_property(fade_rect, "modulate:a", 0.0, fade_duration)

func _on_back_pressed() -> void:
	# Disable button to prevent double-clicking during the fade
	back_button.disabled = true
	
	var tween = create_tween()
	tween.tween_property(fade_rect, "modulate:a", 1.0, fade_duration)
	await tween.finished
	
	get_tree().change_scene_to_file("res://ui/main_menu.tscn")

func _on_volume_changed(value: float) -> void:
	SettingsManager.set_volume(value)

func _on_fullscreen_toggled(pressed: bool) -> void:
	SettingsManager.set_fullscreen(pressed)
