shader_type canvas_item;

// Sun position relative to the sprite (X: -1 left to 1 right, Y: -1 top to 1 bottom)
uniform vec2 light_direction = vec2(0.5, -0.5);

// Warm Sunset Palette
uniform vec4 sun_rim_color : source_color = vec4(1.0, 0.82, 0.35, 1.0); // Rich golden-orange
uniform vec4 warm_wash_color : source_color = vec4(1.0, 0.72, 0.42, 1.0); // Overall sunset atmosphere
uniform vec4 bounce_light_color : source_color = vec4(0.95, 0.55, 0.25, 1.0); // Warm water reflection from below
uniform vec4 deep_shadow_color : source_color = vec4(0.38, 0.28, 0.35, 1.0); // Warm plum-tinted shadow

// Realism & Softness Controls
uniform float rim_spread : hint_range(1.0, 30.0) = 12.0; // Higher = softer, more realistic light bleed
uniform float rim_intensity : hint_range(0.0, 2.0) = 0.75;
uniform float subsurface_glow : hint_range(0.0, 1.5) = 0.45; // Makes bright greens/yellows glow in the sun
uniform float warmth_tint : hint_range(0.0, 1.0) = 0.35; // Blends sprite colors into the golden hour mood
uniform float water_bounce : hint_range(0.0, 1.0) = 0.25; // Adds orange glow to the bottom edges

void fragment() {
	vec4 base_color = texture(TEXTURE, UV);
	vec2 dir = normalize(light_direction);
	
	// 1. Multi-Sample Feathered Rim (avoids harsh cartoon outlines)
	float a1 = texture(TEXTURE, UV + dir * TEXTURE_PIXEL_SIZE * (rim_spread * 0.33)).a;
	float a2 = texture(TEXTURE, UV + dir * TEXTURE_PIXEL_SIZE * (rim_spread * 0.66)).a;
	float a3 = texture(TEXTURE, UV + dir * TEXTURE_PIXEL_SIZE * rim_spread).a;
	float soft_alpha = (a1 + a2 + a3) / 3.0;
	float rim_mask = clamp(base_color.a - soft_alpha, 0.0, 1.0);
	
	// 2. Luminance & Subsurface Scattering (bright painted highlights catch extra golden light)
	float luminance = dot(base_color.rgb, vec3(0.299, 0.587, 0.114));
	float sss = smoothstep(0.35, 0.85, luminance) * subsurface_glow;
	
	// 3. Vertical Lighting (Sunlit top -> Warm shadow middle -> Orange water bounce at bottom)
	vec3 vertical_light = mix(vec3(1.0), deep_shadow_color.rgb, smoothstep(0.2, 0.85, UV.y));
	float bottom_edge = smoothstep(0.75, 1.0, UV.y) * water_bounce;
	
	// Combine base color with atmospheric warmth and shadows
	vec3 tinted = mix(base_color.rgb, base_color.rgb * warm_wash_color.rgb, warmth_tint);
	vec3 shaded = tinted * vertical_light;
	
	// Additive light passes (soft sun wrap, translucent foliage glow, and water bounce)
	vec3 final_rgb = shaded;
	final_rgb += sun_rim_color.rgb * rim_mask * rim_intensity * (0.5 + 0.5 * luminance);
	final_rgb += sun_rim_color.rgb * sss * (0.4 + 0.6 * rim_mask);
	final_rgb += bounce_light_color.rgb * bottom_edge;
	
	COLOR = vec4(final_rgb, base_color.a);
}
