shader_type spatial;
render_mode cull_disabled;

uniform vec3 base_color : source_color = vec3(0.11, 0.25, 0.08);
uniform vec3 tip_color_a : source_color = vec3(0.36, 0.58, 0.16);
uniform vec3 tip_color_b : source_color = vec3(0.52, 0.64, 0.20);
uniform vec2 wind_direction = vec2(1.0, 0.35);
uniform float wind_speed : hint_range(0.0, 5.0) = 1.4;
uniform float wind_strength : hint_range(0.0, 1.0) = 0.18;
uniform float wind_scale : hint_range(0.01, 1.0) = 0.12;
uniform float translucency : hint_range(0.0, 1.0) = 0.35;
uniform float fade_start : hint_range(5.0, 120.0) = 28.0;
uniform float fade_end : hint_range(10.0, 180.0) = 52.0;

varying float v_height;
varying float v_variation;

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
	float wave = sin(dot(world_origin.xz, dir) * wind_scale + TIME * wind_speed + phase * 6.28318);
	float gust = sin(dot(world_origin.xz, dir.yx * vec2(-1.0, 1.0)) * (wind_scale * 0.45) + TIME * (wind_speed * 0.6));
	float bend = (wave * 0.65 + gust * 0.35 + 0.2) * wind_strength * (v_height * v_height) * dist_fade;

	VERTEX.x += dir.x * bend;
	VERTEX.z += dir.y * bend;
	VERTEX.y -= abs(bend) * 0.22;

	// Blend normal upward so grass shades smoothly like a lush field.
	NORMAL = normalize(mix(NORMAL, vec3(0.0, 1.0, 0.0), 0.65));
}

void fragment() {
	vec3 tip_color = mix(tip_color_a, tip_color_b, v_variation);
	float gradient = smoothstep(0.0, 0.9, v_height);
	// Strong grounded root ambient occlusion so grass-bushes have rich depth and self-shadowing.
	float root_ao = mix(0.48, 1.08, gradient);
	ALBEDO = mix(base_color, tip_color, gradient) * root_ao;
	ROUGHNESS = mix(0.90, 0.60, gradient);
	SPECULAR = 0.22;
	BACKLIGHT = tip_color * translucency * gradient;
}
