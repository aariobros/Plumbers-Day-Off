shader_type canvas_item;

// Drag your Cloud PNG directly into this slot in Shader Parameters!
uniform sampler2D cloud_texture : source_color, repeat_enable, filter_linear_mipmap;

// Wrapping & Speed
uniform float scroll_speed : hint_range(-0.5, 0.5) = 0.02;
uniform float seam_blend_width : hint_range(0.0, 0.5) = 0.15;

// Realistic Cloud Morphing
uniform float morph_speed : hint_range(0.0, 2.0) = 0.2;
uniform float morph_strength : hint_range(0.0, 0.03) = 0.006;

// Sunset Light Scattering & Depth
uniform vec2 sun_position = vec2(0.55, 0.45);
uniform vec4 sun_glow_color : source_color = vec4(1.0, 0.88, 0.55, 1.0);
uniform float sun_scatter_strength : hint_range(0.0, 1.5) = 0.65;
uniform vec4 underside_shadow : source_color = vec4(0.68, 0.38, 0.38, 1.0);
uniform float shadow_depth : hint_range(0.0, 1.0) = 0.4;

vec2 hash22(vec2 p) {
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return -1.0 + 2.0 * fract(sin(p) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(dot(hash22(i), f), dot(hash22(i + vec2(1.0, 0.0)), f - vec2(1.0, 0.0)), u.x),
		mix(dot(hash22(i + vec2(0.0, 1.0)), f - vec2(0.0, 1.0)), dot(hash22(i + vec2(1.0, 1.0)), f - vec2(1.0, 1.0)), u.x),
		u.y
	);
}

vec4 sample_wrapping_cloud(vec2 uv, float blend_w) {
	// Hardware repeat handles wrapping automatically because of `repeat_enable`
	vec4 main_tex = texture(cloud_texture, uv);

	if (blend_w <= 0.001) {
		return main_tex;
	}

	// Cross-fade the left and right edges so a non-seamless PNG wraps smoothly
	float x = fract(uv.x);
	vec4 offset_tex = texture(cloud_texture, vec2(uv.x + 0.5, uv.y));
	float edge_dist = min(x, 1.0 - x);
	float mask = smoothstep(0.0, blend_w, edge_dist);

	return mix(offset_tex, main_tex, mask);
}

void fragment() {
	// 1. Scroll the entire UV space horizontally
	float scrolled_x = UV.x + TIME * scroll_speed;

	// 2. Seamless circular billowing
	float angle = fract(scrolled_x) * 6.2831853;
	vec2 loop_coord = vec2(cos(angle), sin(angle)) * 3.0 + vec2(0.0, UV.y * 6.0);
	float billow = noise(loop_coord + vec2(TIME * morph_speed, 0.0)) * 0.65
				 + noise(loop_coord * 2.1 - vec2(0.0, TIME * morph_speed * 0.7)) * 0.35;

	vec2 warped_uv = vec2(
		scrolled_x + billow * morph_strength,
		clamp(UV.y + billow * morph_strength * 0.5, 0.001, 0.999)
	);

	// 3. Sample the custom repeating texture
	vec4 cloud_tex = sample_wrapping_cloud(warped_uv, seam_blend_width);

	// 4. Sunset Light Scattering
	float dist_to_sun = distance(UV, sun_position);
	float sun_proximity = smoothstep(0.65, 0.05, dist_to_sun);
	float thin_edge = (1.0 - cloud_tex.a) * cloud_tex.a * 4.0;

	// 5. Underside shadow
	float bottom_shade = smoothstep(0.2, 0.85, UV.y) * shadow_depth;
	vec3 col = mix(cloud_tex.rgb, cloud_tex.rgb * underside_shadow.rgb, bottom_shade);

	// Golden sun scatter
	col += sun_glow_color.rgb * (sun_proximity * 0.45 + thin_edge * 0.55) * sun_scatter_strength;

	// Use the scrolled texture's alpha directly (multiplied only by vertex modulate)
	COLOR = vec4(col, cloud_tex.a * COLOR.a);
}
