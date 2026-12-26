shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled, depth_draw_never, depth_test_disabled;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D normal_roughness_texture : hint_normal_roughness_texture, filter_nearest, repeat_disable;

uniform vec3 outline_color : source_color = vec3(0.58, 0.62, 0.68);
uniform float outline_alpha : hint_range(0.0, 1.0) = 0.20;
uniform float outline_thickness : hint_range(0.5, 3.0) = 1.0;
uniform float depth_threshold : hint_range(0.001, 0.5) = 0.085;
uniform float normal_threshold : hint_range(0.05, 1.5) = 1.25;
uniform float fade_start : hint_range(5.0, 300.0) = 16.0;
uniform float max_distance : hint_range(10.0, 600.0) = 42.0;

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

vec3 get_view_normal(vec2 uv) {
	return normalize(texture(normal_roughness_texture, uv).xyz * 2.0 - 1.0);
}

void fragment() {
	vec2 texel = (1.0 / VIEWPORT_SIZE) * outline_thickness;
	vec2 uv = SCREEN_UV;

	vec2 uv_l = uv + vec2(-texel.x, 0.0);
	vec2 uv_r = uv + vec2(texel.x, 0.0);
	vec2 uv_d = uv + vec2(0.0, -texel.y);
	vec2 uv_u = uv + vec2(0.0, texel.y);

	float d_c = get_linear_depth(uv, INV_PROJECTION_MATRIX);
	float d_l = get_linear_depth(uv_l, INV_PROJECTION_MATRIX);
	float d_r = get_linear_depth(uv_r, INV_PROJECTION_MATRIX);
	float d_d = get_linear_depth(uv_d, INV_PROJECTION_MATRIX);
	float d_u = get_linear_depth(uv_u, INV_PROJECTION_MATRIX);

	// Relative depth difference keeps line weight consistent across distances.
	float depth_diff = (abs(d_l - d_c) + abs(d_r - d_c) + abs(d_d - d_c) + abs(d_u - d_c)) / max(d_c, 0.1);
	float depth_edge = smoothstep(depth_threshold, depth_threshold * 2.0, depth_diff);

	// Normal discontinuity catches sharp ridges and creases on objects.
	vec3 n_c = get_view_normal(uv);
	vec3 n_l = get_view_normal(uv_l);
	vec3 n_r = get_view_normal(uv_r);
	vec3 n_d = get_view_normal(uv_d);
	vec3 n_u = get_view_normal(uv_u);

	float normal_diff = length(n_l - n_c) + length(n_r - n_c) + length(n_d - n_c) + length(n_u - n_c);
	float normal_edge = smoothstep(normal_threshold, normal_threshold * 1.8, normal_diff);

	// Find closest depth among neighbors so silhouettes against the sky still get outlined.
	float min_depth = min(d_c, min(min(d_l, d_r), min(d_d, d_u)));
	float distance_fade = 1.0 - smoothstep(fade_start, max_distance, min_depth);

	// Outer silhouette depth outline only — prevents sphere-by-sphere seam lines on the fox and trees.
	float edge = depth_edge;

	ALBEDO = outline_color;
	ALPHA = edge * outline_alpha * distance_fade;
}
