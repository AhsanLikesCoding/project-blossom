shader_type spatial;
render_mode cull_disabled;

uniform vec3 base_color : source_color = vec3(0.09, 0.27, 0.11);
uniform vec3 tip_color_a : source_color = vec3(0.42, 0.72, 0.17);
uniform vec3 tip_color_b : source_color = vec3(0.72, 0.86, 0.22);
uniform vec2 wind_direction = vec2(1.0, 0.42);
uniform float wind_speed : hint_range(0.0, 5.0) = 1.65;
uniform float wind_strength : hint_range(0.0, 1.0) = 0.30;
uniform float wind_scale : hint_range(0.01, 1.0) = 0.065;
uniform float translucency : hint_range(0.0, 1.0) = 0.52;
uniform float fade_start : hint_range(5.0, 120.0) = 28.0;
uniform float fade_end : hint_range(10.0, 180.0) = 52.0;
uniform vec3 trampler_pos[4];
uniform float trampler_radius : hint_range(0.5, 4.0) = 1.85;
uniform float trample_strength : hint_range(0.0, 2.0) = 1.05;

varying float v_height;
varying float v_variation;
varying float v_gust_band;

void vertex() {
	v_height = clamp(1.0 - UV.y, 0.0, 1.0);
	v_variation = INSTANCE_CUSTOM.r;
	float phase = INSTANCE_CUSTOM.g;

	vec3 world_origin = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float cam_dist = distance(world_origin, CAMERA_POSITION_WORLD);

	// Smoothly shrink distant grass tufts into the ground so far grass disappears cleanly.
	float dist_fade = 1.0 - smoothstep(fade_start, fade_end, cam_dist);
	VERTEX *= dist_fade;

	vec2 dir = normalize(wind_direction);
	// Broad sweeping Breath of the Wild rolling meadow wind bands in true world space!
	float macro_wave = sin(dot(world_origin.xz, dir) * wind_scale - TIME * wind_speed);
	float cross_wave = sin(dot(world_origin.xz, dir.yx * vec2(-1.0, 1.0)) * (wind_scale * 0.55) - TIME * (wind_speed * 0.62));
	float gust_band = smoothstep(-0.25, 0.85, macro_wave * 0.72 + cross_wave * 0.28);
	float flutter = sin(TIME * (wind_speed * 2.1) + phase * 6.28318) * 0.14;
	v_gust_band = gust_band;

	float bend = (gust_band * 0.95 + 0.18 + flutter) * wind_strength * (v_height * v_height) * dist_fade;
	vec3 local_wind = transpose(mat3(MODEL_MATRIX)) * vec3(dir.x * bend, 0.0, dir.y * bend);
	VERTEX.x += local_wind.x;
	VERTEX.z += local_wind.z;
	VERTEX.y -= abs(bend) * 0.28;

	// Interactive grass bending under footsteps: bends outward/flat toward the land
	// and springs right back upright on the exact same spot once stepped off.
	float h2 = v_height * v_height * dist_fade;
	vec3 w_vert = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 push_xz = vec2(0.0);
	float flatten = 0.0;
	for (int i = 0; i < 4; i++) {
		vec3 dt = w_vert - trampler_pos[i];
		float d_xz = length(dt.xz);
		float v_mask = 1.0 - smoothstep(0.45, 2.2, abs(dt.y));
		float f = (1.0 - smoothstep(0.08, trampler_radius, d_xz)) * v_mask;
		if (f > 0.001) {
			vec2 out_dir = d_xz > 0.001 ? (dt.xz / d_xz) : vec2(1.0, 0.0);
			push_xz += out_dir * f * trample_strength;
			flatten = max(flatten, f);
		}
	}
	vec3 local_push = transpose(mat3(MODEL_MATRIX)) * vec3(push_xz.x, 0.0, push_xz.y);
	VERTEX.x += local_push.x * 0.68 * h2;
	VERTEX.z += local_push.z * 0.68 * h2;
	VERTEX.y -= flatten * 0.62 * h2;

	// Smooth painterly upward normals so the whole field shades like Hyrule meadow!
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.90));
}

void fragment() {
	vec3 tip_color = mix(tip_color_a, tip_color_b, clamp(v_variation * 0.55 + v_gust_band * 0.55, 0.0, 1.0));
	float gradient = smoothstep(0.0, 0.88, v_height);
	// Soft grounded root ambient occlusion + warm rolling gust sheen at blade tips.
	float root_ao = mix(0.56, 1.12, gradient);
	vec3 sheen = vec3(0.14, 0.18, 0.04) * v_gust_band * gradient;
	ALBEDO = mix(base_color, tip_color, gradient) * root_ao + sheen;
	ROUGHNESS = mix(0.88, 0.54, gradient);
	SPECULAR = 0.26;
	BACKLIGHT = tip_color * translucency * gradient * (0.72 + 0.48 * v_gust_band);
}
