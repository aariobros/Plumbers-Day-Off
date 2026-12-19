shader_type canvas_item;

uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap;

uniform float night_mix : hint_range(0.0, 1.0) = 1.0;
uniform vec3 night_sky_top : source_color = vec3(0.03, 0.06, 0.16);
uniform vec3 night_sky_horizon : source_color = vec3(0.10, 0.20, 0.42);
uniform vec3 night_water_color : source_color = vec3(0.04, 0.14, 0.34);
uniform vec3 moonlight_tint : source_color = vec3(0.55, 0.72, 1.0);
uniform float horizon_y : hint_range(0.0, 1.0) = 0.56;
uniform float darkness : hint_range(0.1, 1.0) = 0.48;

// Star settings
uniform float star_density : hint_range(10.0, 150.0) = 65.0;
uniform float star_brightness : hint_range(0.0, 2.0) = 1.1;
uniform float twinkle_speed : hint_range(0.0, 10.0) = 3.0;

// Hash helper for procedural star placement
vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453123);
}

void fragment() {
	vec3 col = texture(screen_texture, SCREEN_UV).rgb;
	
	// 1. Keep the same smooth warmth mask for the sky/water
	float foliage_green = max(0.0, col.g - col.r * 0.88) * 1.35;
	float warmth = clamp((col.r - col.b) - foliage_green, 0.0, 1.0);
	float sky_water_mask = smoothstep(0.05, 0.45, warmth);
	
	// 2. Deep midnight gradient
	vec3 sky_grad = mix(night_sky_top, night_sky_horizon, smoothstep(0.0, horizon_y, SCREEN_UV.y));
	vec3 target_tint = mix(sky_grad, night_water_color, smoothstep(horizon_y - 0.02, horizon_y + 0.04, SCREEN_UV.y));
	
	// 3. Preserve water ripples & turn the sun into a glowing moon
	float lum = dot(col, vec3(0.299, 0.587, 0.114));
	float moon_glow = smoothstep(0.82, 0.99, lum);
	vec3 night_sky_water = mix(target_tint * (lum * 1.45 + 0.15), moonlight_tint * 1.15, moon_glow);
	
	// 4. Procedural twinkling stars (masked strictly to the upper sky)
	vec2 aspect_uv = vec2(SCREEN_UV.x * 1.777, SCREEN_UV.y); // Corrects 16:9 aspect ratio so stars stay round
	vec2 grid_id = floor(aspect_uv * star_density);
	vec2 grid_uv = fract(aspect_uv * star_density) - 0.5;
	vec2 rnd = hash22(grid_id);
	
	float stars = 0.0;
	// Only spawn stars in ~20% of grid cells for a natural, varied spread
	if (rnd.x > 0.80) {
		vec2 offset = (rnd - 0.5) * 0.65;
		float dist = length(grid_uv - offset);
		float radius = mix(0.03, 0.11, fract(rnd.y * 13.7));
		float dot_mask = smoothstep(radius, 0.0, dist);
		
		// Individual twinkle phase per star
		float twinkle = 0.55 + 0.45 * sin(TIME * twinkle_speed + rnd.y * 62.83);
		stars = dot_mask * twinkle * star_brightness;
	}
	
	// Fade stars out near the horizon, over the bright moon, and off the mountains
	float upper_sky_fade = 1.0 - smoothstep(0.08, horizon_y * 0.85, SCREEN_UV.y);
	float not_moon = 1.0 - smoothstep(0.75, 0.92, lum);
	float final_stars = stars * sky_water_mask * upper_sky_fade * not_moon;
	
	night_sky_water += mix(vec3(0.8, 0.9, 1.0), vec3(1.0, 0.95, 0.85), rnd.x) * final_stars;
	
	// 5. Cool moonlit terrain shadows + rim lighting
	vec3 dark_terrain = col * vec3(0.45, 0.58, 0.95) * darkness;
	dark_terrain += moonlight_tint * smoothstep(0.65, 0.95, lum) * 0.28;
	
	vec3 final_night = mix(dark_terrain, night_sky_water, sky_water_mask);
	
	COLOR = vec4(mix(col, clamp(final_night, 0.0, 1.0), night_mix), 1.0);
}
