shader_type canvas_item;

// Movement and Wave Controls
uniform float speed : hint_range(0.0, 5.0) = 1.1;
uniform float frequency : hint_range(0.0, 100.0) = 28.0;
uniform float amplitude : hint_range(0.0, 0.05) = 0.007;

// Painterly Sea Foam Controls
uniform vec4 foam_color : source_color = vec4(1.0, 0.96, 0.86, 0.92);
uniform vec4 foam_shadow_color : source_color = vec4(0.85, 0.45, 0.18, 0.45);
uniform float foam_scale : hint_range(4.0, 50.0) = 16.0;
uniform float foam_amount : hint_range(0.0, 1.0) = 0.38;
uniform float shore_foam_height : hint_range(0.0, 0.3) = 0.06;

// Realistic Sun Path & Water Shading
uniform float sun_position_x : hint_range(0.0, 1.0) = 0.38;
uniform vec4 sun_glint_color : source_color = vec4(1.0, 0.95, 0.65, 1.0);
uniform float sun_reflection_strength : hint_range(0.0, 1.5) = 0.65;
uniform float wave_shading : hint_range(0.0, 0.5) = 0.16;
uniform float seam_blend_width : hint_range(0.01, 0.45) = 0.15;

vec2 hash2(vec2 p, float period_x) {
	p.x = mod(p.x, period_x);
	p = vec2(dot(p, vec2(127.1, 311.7)), dot(p, vec2(269.5, 183.3)));
	return fract(sin(p) * 43758.5453123);
}

float periodic_noise(vec2 p, float period_x) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);

	float a = hash2(i, period_x).x;
	float b = hash2(i + vec2(1.0, 0.0), period_x).x;
	float c = hash2(i + vec2(0.0, 1.0), period_x).x;
	float d = hash2(i + vec2(1.0, 1.0), period_x).x;

	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float periodic_voronoi(vec2 p, float period_x) {
	vec2 n = floor(p);
	vec2 f = fract(p);
	float min_dist = 1.0;

	for (int j = -1; j <= 1; j++) {
		for (int i = -1; i <= 1; i++) {
			vec2 g = vec2(float(i), float(j));
			vec2 o = hash2(n + g, period_x);
			o = 0.5 + 0.38 * sin(TIME * speed * 0.55 + TAU * o);
			vec2 r = g + o - f;
			min_dist = min(min_dist, dot(r, r));
		}
	}
	return sqrt(min_dist);
}

void fragment() {
	vec2 base_uv = UV;
	float time = TIME * speed;

	// 1. LOCK SEAM MASK TO STATIC SPRITE EDGE
	float dist_from_edge = min(base_uv.x, 1.0 - base_uv.x);
	float blend_mask = smoothstep(0.0, seam_blend_width, dist_from_edge);

	// 2. NON-LINEAR HORIZON DEPTH (Realistic Foreshortening)
	// Compresses waves tightly near the horizon (y=0) and opens them up in foreground (y=1)
	float depth = pow(base_uv.y, 1.65);
	float foreshorten = mix(9.0, 1.0, depth);

	float n_broad = periodic_noise(vec2(base_uv.x * 6.0, depth * 12.0 - time * 0.4), 6.0);
	float n_detail = periodic_noise(vec2(base_uv.x * 18.0, depth * 28.0 + time * 0.3), 18.0);

	// Layered ocean swells rolling toward the camera
	float swell_1 = sin(depth * frequency + time + n_broad * 3.0);
	float swell_2 = cos(depth * (frequency * 0.52) - time * 0.65 + base_uv.x * TAU * 2.0 + n_detail * 1.5);
	float wave_height = swell_1 * 0.65 + swell_2 * 0.35;

	float wave_y = cos(base_uv.x * TAU * 3.0 + time * 0.8 + n_broad * 2.0);
	float edge_guard = sin(base_uv.y * PI);

	vec2 waved_uv = base_uv;
	waved_uv.x += wave_height * amplitude * depth;
	waved_uv.y += wave_y * (amplitude * 0.45) * edge_guard;

	// 3. SEAMLESS TEXTURE SAMPLING
	vec2 uv1 = vec2(fract(waved_uv.x), waved_uv.y);
	vec2 uv2 = vec2(fract(waved_uv.x + 0.5), waved_uv.y);

	vec2 dx = dFdx(waved_uv);
	vec2 dy = dFdy(waved_uv);

	vec4 col1 = textureGrad(TEXTURE, uv1, dx, dy);
	vec4 col2 = textureGrad(TEXTURE, uv2, dx, dy);
	vec4 water_col = mix(col2, col1, blend_mask);

	// 4. SUBTLE 3D WAVE VOLUME SHADING (Light on crests, warm shadow in troughs)
	float trough_shadow = smoothstep(0.1, -0.8, wave_height) * wave_shading * smoothstep(0.0, 0.25, base_uv.y);
	water_col.rgb = mix(water_col.rgb, water_col.rgb * vec3(0.78, 0.62, 0.52), trough_shadow);

	// 5. ORGANIC PAINTERLY SEA FOAM
	float cell_period = floor(foam_scale);
	// Squash cells vertically by foreshorten so distant foam reads as thin horizontal lines
	vec2 foam_uv = vec2(
		waved_uv.x * cell_period + n_broad * 0.65,
		depth * (cell_period * 0.35) * foreshorten - time * 0.25
	);
	float voronoi = periodic_voronoi(foam_uv, cell_period);

	// Combine Voronoi webbing with broad organic patches so foam breaks up naturally
	float foam_web = smoothstep(0.46, 0.66, voronoi + (n_detail - 0.5) * 0.22);
	float organic_clumping = smoothstep(1.0 - foam_amount, 1.0, n_broad * 0.65 + n_detail * 0.35);

	// Foam forms primarily on breaking wave crests, fading cleanly near the horizon
	float horizon_fade = smoothstep(0.03, 0.22, base_uv.y);
	float crest_mask = smoothstep(0.15, 0.75, wave_height + (n_broad - 0.5) * 0.4);
	float open_foam = foam_web * crest_mask * organic_clumping * horizon_fade;

	// Foreground lapping foam along bottom edge
	float shore_wave = sin(base_uv.x * TAU * 2.0 + time * 1.0 + n_broad * 2.5) * 0.015;
	float shore_mask = smoothstep(1.0 - shore_foam_height + shore_wave, 1.0, base_uv.y);
	float shore_foam = shore_mask * smoothstep(0.32, 0.58, voronoi + n_detail * 0.25);

	float total_foam = clamp(open_foam + shore_foam, 0.0, 1.0);

	// 6. REALISTIC SUN REFLECTION PATH ON WATER
	// Widens slightly as it approaches the foreground camera
	float sun_dist_x = abs(base_uv.x - sun_position_x + wave_height * 0.04);
	float path_width = mix(0.06, 0.24, base_uv.y);
	float sun_column = exp(-pow(sun_dist_x / path_width, 2.0));

	// Broken up by wave slopes so the sun sparkles across individual ripples
	float ripple_catch = smoothstep(0.15, 0.85, wave_height * 0.6 + n_detail * 0.5);
	float sun_glint = sun_column * ripple_catch * sun_reflection_strength * smoothstep(0.01, 0.12, base_uv.y);

	// 7. COMPOSITE WITH PAINTERLY FOAM UNDER-SHADOW
	// Add a slight warm shadow just beneath thick foam so it sits *on* the water
	float foam_lip = smoothstep(0.15, 0.55, total_foam) * (1.0 - smoothstep(0.55, 0.9, total_foam));
	vec3 final_rgb = mix(water_col.rgb, foam_shadow_color.rgb, foam_lip * foam_shadow_color.a);
	final_rgb = mix(final_rgb, foam_color.rgb, total_foam * foam_color.a);
	final_rgb += sun_glint_color.rgb * sun_glint;

	COLOR = vec4(final_rgb, water_col.a);
}
