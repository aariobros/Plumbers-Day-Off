extends CanvasLayer
@export var current_theme : AudioStream

@export var scroll_speed :float = 50.0

var scroll_pos := 0.0



@onready var panel_container: PanelContainer = $PanelContainer
@onready var animation_player: AnimationPlayer = $AnimationPlayer

@onready var scroll_container: ScrollContainer = $PanelContainer/ScrollContainer
@onready var label: Label = $PanelContainer/ScrollContainer/HBoxContainer/Label
@onready var container: HBoxContainer = $PanelContainer/ScrollContainer/HBoxContainer



# Called when the node enters the scene tree for the first time.
func _ready() -> void:
	label.text = " ".repeat(int(panel_container.size.x/5))+"Now Playing: "+ MusicHandler.Music.stream.resource_path.get_file().get_basename() + " ".repeat(int(panel_container.size.x/5))
	animation_player.play("coming in")
	pass # Replace with function body.


# Called every frame. 'delta' is the elapsed time since the previous frame.
func _process(delta: float) -> void:
	scroll_pos += scroll_speed * delta
	scroll_container.scroll_horizontal = int(scroll_pos)
	
	
	var content_width = container.size.x
	var visible_width = scroll_container.size.x

	var true_max_scroll = content_width - visible_width

	if scroll_pos >= true_max_scroll:
		if not animation_player.is_playing():
			GET_OUT()
	pass

func GET_OUT():
	animation_player.play("coming out")
	await animation_player.animation_finished
	queue_free()
