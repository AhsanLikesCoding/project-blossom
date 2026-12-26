shader_type spatial;

uniform vec3 steel_color : source_color = vec3(0.84, 0.88, 0.94);
uniform vec3 edge_color : source_color = vec3(0.98, 0.99, 1.0);
uniform vec3 fuller_color : source_color = vec3(0.32, 0.36, 0.44);
uniform vec3 rune_color : source_color = vec3(0.58, 0.82, 1.0);
uniform float rune_strength : hint_range(0.0, 2.0) = 0.55;
uniform float metal_roughness : hint_range(0.05, 0.8) = 0.16;

varying vec3 v_local_pos;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x),
		f.y
	);
}

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	// UV.x = blade length (0 guard -> 1 tip), UV.y = cross-section edge (0 edge, 0.5 center ridge/fuller, 1 edge).
	float edge_dist = abs(UV.y - 0.5) * 2.0; // 0 = center fuller, 1 = razor edge
	float edge_bevel = smoothstep(0.62, 0.96, edge_dist);
	float in_fuller = (1.0 - smoothstep(0.0, 0.28, edge_dist)) * (1.0 - smoothstep(0.58, 0.72, UV.x)) * smoothstep(0.02, 0.08, UV.x);

	// Brushed forged steel / subtle Damascus wave grain.
	float brush = noise(vec2(UV.x * 48.0, UV.y * 10.0));
	float damascus = sin(UV.x * 26.0 + noise(UV * vec2(14.0, 6.0)) * 5.0) * 0.5 + 0.5;
	float grain = mix(0.88, 1.10, brush * 0.55 + damascus * 0.45);

	vec3 col = steel_color * grain;
	col = mix(col, fuller_color * (0.9 + 0.2 * brush), in_fuller);
	col = mix(col, edge_color, edge_bevel);

	// Soft animated rune shimmer running softly inside the fuller channel.
	float rune_pulse = sin(UV.x * 38.0 - TIME * 2.6) * 0.5 + 0.5;
	float rune_mask = in_fuller * smoothstep(0.72, 0.95, rune_pulse) * (0.45 + 0.55 * sin(TIME * 1.8));

	float fresnel = pow(1.0 - max(dot(NORMAL, VIEW), 0.0), 4.0);
	ALBEDO = col;
	METALLIC = mix(0.92, 0.98, edge_bevel);
	ROUGHNESS = mix(mix(metal_roughness, 0.34, in_fuller), 0.08, edge_bevel);
	SPECULAR = 0.85;
	EMISSION = rune_color * rune_mask * rune_strength + edge_color * fresnel * 0.22;
}
