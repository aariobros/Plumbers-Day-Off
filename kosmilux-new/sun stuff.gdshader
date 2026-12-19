shader_type canvas_item;

render_mode blend_add;

// Position & Aspect Ratio (Automatically updated by your ColorRect script)
uniform vec2 sun_position = vec2(0.45, 0.34);
uniform float aspect_ratio = 1.777;

// Stylized Colors (Tuned for crisp cyan/white rings + warm sunset option)
uniform vec4 core_color : source_color = vec4(1.0, 0.98, 0.9, 1.0);
uniform vec4 ring_color : source_color = vec4(0.65, 0.92, 1.0, 1.0);
uniform vec4 inner_glow_color : source_color = vec4(0.45, 0.85, 1.0, 1.0);

// Controls
uniform float flare_intensity : hint_range(0.0, 2.0) = 0.85;
uniform float hex_rotation : hint_range(-3.14, 3.14) = 0.25;
uniform float rainbow_strength : hint_range(0.0, 1.0) = 0.25;

// Signed distance to a regular hexagon
float sd_hexagon(vec2 p, float r, float angle) {
	float c = cos(angle);
	float s = sin(angle);
	p = mat2(vec2(c, -s), vec2(s, c)) * p;
	const vec3 k = vec3(-0.866025404, 0.5, 0.577350269);
	p = abs(p);
	p -= 2.0 * min(dot(k.xy, p), 0.0) * k.xy;
	p -= vec2(clamp(p.x, -k.z * r, k.z * r), r);
	return length(p) * sign(p.y);
}

// Crisp hollow hexagonal aperture ring with faint translucent fill
vec3 hex_ring(vec2 uv, vec2 pos, float radius, float thickness, vec3 col, float fill_alpha) {
	float d = sd_hexagon(uv - pos, radius, hex_rotation);
	float outline = 1.0 - smoothstep(0.0, thickness, abs(d));
	float fill = (1.0 - smoothstep(-thickness, 0.0, d)) * fill_alpha;
	return col * (outline + fill);
}

// Nested circular bokeh disc with a glowing center and crisp outer ring
vec3 bokeh_circle(vec2 uv, vec2 pos, float radius, float thickness, vec3 outer_col, vec3 center_col) {
	float d = length(uv - pos);
	float rim = 1.0 - smoothstep(0.0, thickness, abs(d - radius));
	float core = smoothstep(radius * 0.75, 0.0, d) * 0.65;
	float fill = (1.0 - smoothstep(radius - thickness, radius, d)) * 0.15;
	return outer_col * (rim + fill) + center_col * core;
}

// Subtle iridescent rainbow arc around the sun
vec3 rainbow_halo(float dist, float target_r, float width) {
	float t = (dist - (target_r - width * 0.5)) / width;
	if (t < 0.0 || t > 1.0) return vec3(0.0);
	float mask = sin(t * PI);
	vec3 spectrum = vec3(
		smoothstep(0.4, 0.9, t),
		sin(t * PI),
		smoothstep(0.6, 0.1, t)
	);
	return spectrum * mask * rainbow_strength;
}

void fragment() {
	vec2 uv_aspect = vec2(UV.x * aspect_ratio, UV.y);
	vec2 sun_aspect = vec2(sun_position.x * aspect_ratio, sun_position.y);
	vec2 to_sun = uv_aspect - sun_aspect;
	float dist = length(to_sun);

	vec2 screen_center = vec2(0.5 * aspect_ratio, 0.5);
	vec2 axis = screen_center - sun_aspect;

	vec3 final_col = vec3(0.0);

	// 1. SOFT SOLAR CORE BLOOM + CROSS STARBURST
	float core_bloom = exp(-dist * 6.5) * 0.55;
	float cross_x = exp(-abs(to_sun.y) * 90.0) * exp(-abs(to_sun.x) * 4.5) * 0.45;
	float cross_y = exp(-abs(to_sun.x) * 90.0) * exp(-abs(to_sun.y) * 4.5) * 0.45;
	final_col += core_color.rgb * (core_bloom + cross_x + cross_y);

	// 2. FAINT DIAGONAL LIGHT SHAFT ALONG THE FLARE AXIS
	vec2 axis_dir = normalize(axis + vec2(0.0001));
	float proj = dot(to_sun, axis_dir);
	float perp = length(to_sun - axis_dir * proj);
	if (proj > 0.0) {
		float beam = exp(-perp * 28.0) * exp(-proj * 1.4) * 0.18;
		final_col += ring_color.rgb * beam;
	}

	// 3. SUBTLE RAINBOW DIFFRACTION ARC
	final_col += rainbow_halo(dist, 0.34, 0.055);

	// 4. LAYERED HEXAGONAL RINGS & NESTED BOKEH GHOSTS (Matching the reference chain)
	// Tight small circles near the sun
	final_col += bokeh_circle(uv_aspect, sun_aspect + axis * 0.32, 0.012, 0.0022, ring_color.rgb, core_color.rgb) * 0.7;
	final_col += bokeh_circle(uv_aspect, sun_aspect + axis * 0.48, 0.022, 0.0025, ring_color.rgb, inner_glow_color.rgb) * 0.85;

	// Prominent double-layered hexagon + bright cyan core
	final_col += hex_ring(uv_aspect, sun_aspect + axis * 0.68, 0.048, 0.0028, ring_color.rgb, 0.12) * 0.95;
	final_col += bokeh_circle(uv_aspect, sun_aspect + axis * 0.68, 0.024, 0.0022, core_color.rgb, inner_glow_color.rgb) * 1.1;

	// Small crisp ring just past the main hexagon
	final_col += bokeh_circle(uv_aspect, sun_aspect + axis * 0.86, 0.016, 0.0022, ring_color.rgb, core_color.rgb) * 0.75;

	// Large, delicate outer hollow hexagon
	final_col += hex_ring(uv_aspect, sun_aspect + axis * 1.18, 0.088, 0.0026, ring_color.rgb, 0.07) * 0.8;

	// Far secondary soft hexagon
	final_col += hex_ring(uv_aspect, sun_aspect + axis * 1.52, 0.042, 0.0025, ring_color.rgb, 0.08) * 0.55;

	// Gentle breathing shimmer
	float shimmer = 0.95 + 0.05 * sin(TIME * 2.2);

	COLOR = vec4(final_col * flare_intensity * shimmer, 1.0);
}
