extends ColorRect

@export var sun_marker: Node2D

func _process(_delta: float) -> void:
	if not sun_marker or not material is ShaderMaterial:
		return

	var viewport_size := get_viewport_rect().size
	if viewport_size.x <= 0.0 or viewport_size.y <= 0.0:
		return

	# Convert the sun's world position (including parallax) into screen pixels
	var screen_pos := sun_marker.get_global_transform_with_canvas().origin

	# Normalize to 0.0 - 1.0 UV space for the shader
	var sun_uv := screen_pos / viewport_size

	material.set_shader_parameter("sun_position", sun_uv)
	material.set_shader_parameter("aspect_ratio", viewport_size.x / viewport_size.y)
