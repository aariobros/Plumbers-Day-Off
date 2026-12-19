shader_type canvas_item;

uniform float sway_speed : hint_range(0.0, 10.0) = 0.5;
uniform float sway_strength : hint_range(0.0, 0.05) = 0.004;
uniform float wave_frequency : hint_range(1.0, 50.0) = 42.0;

// Adjust if needed to match your exact grass green
uniform vec3 target_grass_color : source_color = vec3(0.45, 0.72, 0.12);
uniform float color_tolerance : hint_range(0.05, 1.0) = 0.42;

void fragment() {
	vec2 uv = UV;
	vec4 base_col = texture(TEXTURE, uv);
	
	// Check if the pixel is green (more green than red/blue) and close to grass color
	float green_dominance = base_col.g - max(base_col.r, base_col.b);
	float color_dist = distance(base_col.rgb, target_grass_color);
	
	// Create a smooth 0.0 to 1.0 mask (1.0 = grass, 0.0 = rock)
	float grass_mask = smoothstep(0.02, 0.15, green_dominance) 
					 * (1.0 - smoothstep(color_tolerance * 0.5, color_tolerance, color_dist));
	
	// Calculate horizontal wind wave
	float wind = sin(TIME * sway_speed + uv.x * wave_frequency) 
			   + cos(TIME * (sway_speed * 0.6) + uv.x * (wave_frequency * 1.7)) * 0.4;
	
	// Shift UV horizontally only where the grass mask is active
	vec2 swayed_uv = uv;
	swayed_uv.x += wind * sway_strength * grass_mask;
	
	// Sample the shifted texture, ensuring we don't pull rock colors onto grass tips
	vec4 swayed_col = texture(TEXTURE, swayed_uv);
	float swayed_green = swayed_col.g - max(swayed_col.r, swayed_col.b);
	
	if (grass_mask > 0.1 && swayed_green > 0.02) {
		COLOR = swayed_col;
	} else {
		COLOR = base_col;
	}
}
