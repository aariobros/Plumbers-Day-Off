extends Control

@export var current_theme : AudioStream
@export var mainmusic: AudioStream 


const TEST: PackedScene = preload("uid://y3gms4eaw1co")
const SETTINGS_SCENE_UID := "uid://vi8m6mkuliyb"

@onready var title_bg: TextureRect = $mainmenu/bg


@onready var title: Control = $logo
@onready var buttons: Control = $mainmenu/bg/container
@onready var textbox: Control = $logo/text
@onready var start_button: BaseButton = $mainmenu/bg/container/Start
@onready var settings_button: BaseButton = $mainmenu/bg/container/Settings
@onready var quit_button: BaseButton = $mainmenu/bg/container/Quit




@export var anim_duration: float = 0.6
@export var title_padding: Vector2 = Vector2(32, 32)
@export var fade_duration: float = 0.4
@export var fade_color: Color = Color.BLACK

var title_dismissed: bool = false
var buttons_target_pos: Vector2
var _is_transitioning: bool = false
var _fade_rect: ColorRect

func _ready() -> void:
	_setup_fade_overlay()
	_connect_buttons()

	await get_tree().process_frame
	buttons_target_pos = buttons.position
	buttons.position.x = -buttons.size.x - 50.0



	await _fade_in()

func _setup_fade_overlay() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 100
	add_child(layer)

	_fade_rect = ColorRect.new()
	_fade_rect.color = Color(fade_color.r, fade_color.g, fade_color.b, 1.0)
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(_fade_rect)

func _fade_in() -> void:
	if not _fade_rect:
		return
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween()
	tween.tween_property(_fade_rect, "modulate:a", 0.0, fade_duration)
	await tween.finished
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE

func _fade_out() -> void:
	if not _fade_rect:
		return
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_STOP
	var tween := create_tween()
	tween.tween_property(_fade_rect, "modulate:a", 1.0, fade_duration)
	await tween.finished

func _connect_buttons() -> void:
	if start_button and not start_button.pressed.is_connected(_on_start_pressed):
		start_button.pressed.connect(_on_start_pressed)
	if settings_button and not settings_button.pressed.is_connected(_on_settings_pressed):
		settings_button.pressed.connect(_on_settings_pressed)
	if quit_button and not quit_button.pressed.is_connected(_on_quit_pressed):
		quit_button.pressed.connect(_on_quit_pressed)

func _unhandled_input(event: InputEvent) -> void:
	if title_dismissed or _is_transitioning:
		return
	if event.is_pressed() and (event is InputEventKey or event is InputEventMouseButton):
		title_dismissed = true

		var full_path := mainmusic.resource_path
		print(full_path)
		MusicHandler.change_music(full_path)
		
		#mainmusic.play()
		get_viewport().set_input_as_handled()
		_play_menu_transition()

func _play_menu_transition() -> void:
	var tween := create_tween().set_parallel(true)
	tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tween.tween_property(title, "position", title_padding, anim_duration)
	tween.tween_property(buttons, "position", buttons_target_pos, anim_duration)
	var bottom_offscreen_y := get_viewport_rect().size.y + 50.0
	tween.tween_property(textbox, "position:y", bottom_offscreen_y, anim_duration)

func _on_start_pressed() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	await _fade_out()

	if TEST:
		get_tree().change_scene_to_packed(TEST)

func _on_settings_pressed() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	print("Options pressed")
	await _fade_out()
	if mainmusic:
		mainmusic.stop()
	get_tree().change_scene_to_file(SETTINGS_SCENE_UID)

func _on_quit_pressed() -> void:
	if _is_transitioning:
		return
	_is_transitioning = true
	await _fade_out()
	get_tree().quit()
