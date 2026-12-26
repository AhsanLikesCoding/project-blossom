shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, depth_test_disabled;

// Stylized 3D cinematic post-process filter (replaces harsh cartoon outlines):
// split-toned warm-sun / cool-shadow grading, subtle micro-contrast, and soft vignette.
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;

uniform float saturation : hint_range(0.5, 1.4) = 1.0;
uniform float contrast : hint_range(0.8, 1.4) = 1.0;
uniform float brightness : hint_range(0.6, 1.2) = 1.0;
uniform float vignette_strength : hint_range(0.0, 0.8) = 0.0;
uniform vec3 shadow_tint : source_color = vec3(1.0, 1.0, 1.0);
uniform vec3 highlight_tint : source_color = vec3(1.0, 1.0, 1.0);
uniform float rim_ao_strength : hint_range(0.0, 0.5) = 0.0;

void vertex() {
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
}

float get_linear_depth(vec2 uv, mat4 inv_proj) {
	float raw_depth = texture(depth_texture, uv).r;
	vec3 ndc = vec3(uv * 2.0 - 1.0, raw_depth);
	vec4 view = inv_proj * vec4(ndc, 1.0);
	view.xyz /= view.w;
	return -view.z;
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 col = texture(screen_texture, uv).rgb;

	// Soft screen-space contact depth darkening (subtle 3D separation, zero cartoon ink lines).
	vec2 texel = 1.0 / VIEWPORT_SIZE;
	float d_c = get_linear_depth(uv, INV_PROJECTION_MATRIX);
	float d_l = get_linear_depth(uv + vec2(-texel.x * 1.4, 0.0), INV_PROJECTION_MATRIX);
	float d_r = get_linear_depth(uv + vec2(texel.x * 1.4, 0.0), INV_PROJECTION_MATRIX);
	float d_d = get_linear_depth(uv + vec2(0.0, -texel.y * 1.4), INV_PROJECTION_MATRIX);
	float d_u = get_linear_depth(uv + vec2(0.0, texel.y * 1.4), INV_PROJECTION_MATRIX);
	float max_n = max(max(d_l, d_r), max(d_d, d_u));
	float contact = smoothstep(0.08, 0.35, (max_n - d_c) / max(d_c, 0.25));
	float dist_fade = 1.0 - smoothstep(18.0, 62.0, d_c);
	col *= (1.0 - contact * rim_ao_strength * dist_fade);

	// Film-grade saturation & gentle S-curve contrast
	float luma = dot(col, vec3(0.2126, 0.7152, 0.0722));
	col = mix(vec3(luma), col, saturation);
	col = (col - 0.5) * contrast + 0.5;
	col = max(col, vec3(0.0)) * brightness;

	// Warm sunlit highlights + cool atmospheric shadows (stylized 3D cinematic split-tone)
	vec3 tint = mix(shadow_tint, highlight_tint, smoothstep(0.18, 0.82, luma));
	col *= tint;

	// Subtle soft cinematic vignette framing the center
	vec2 centered = uv * 2.0 - 1.0;
	float vig = 1.0 - vignette_strength * smoothstep(0.52, 1.38, length(centered));
	col *= vig;

	ALBEDO = col;
	ALPHA = 0.0;
}
