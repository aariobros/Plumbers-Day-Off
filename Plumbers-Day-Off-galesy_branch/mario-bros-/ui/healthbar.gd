extends Control

@onready var bar: TextureRect = $Head/bar

const MAX_HP = 8
@export var DisplayHP: int = 8:
	set(i):
		if !is_node_ready(): await ready
		DisplayHP = i
		var hp = bar.texture as AtlasTexture
		hp.region.position.y = (MAX_HP - i) * hp.region.size.y

@export var bounce_scale: Vector2 = Vector2(1.25, 1.25)
@export var bounce_duration: float = 0.2

@export var beats_to_bounce := 2

var _base_scale: Vector2
var _tween: Tween
func _ready() -> void:
	_base_scale = scale
	#pivot_offset = size / 2.0
	# Connect to the signal once
	MusicHandler.beat.connect(_on_beat)

var beat_count := 0
func _on_beat(_beat_number: int) -> void:
	beat_count += 1
	
	if not beat_count >= beats_to_bounce:
		return
	# Kill any active tween if a fast beat overlaps the previous bounce
	if _tween and _tween.is_valid():
		_tween.kill()

	scale = bounce_scale
	_tween = create_tween()
	_tween.tween_property(self, "scale", _base_scale, bounce_duration).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	beat_count = 0
