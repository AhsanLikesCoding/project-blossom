shader_type spatial;

uniform vec3 base_color : source_color = vec3(0.56, 0.54, 0.50);
uniform vec3 accent_color : source_color = vec3(0.42, 0.40, 0.38);
uniform vec3 shadow_tint : source_color = vec3(0.68, 0.72, 0.84);
uniform float tex_scale : hint_range(0.05, 4.0) = 0.45;
uniform float pattern_strength : hint_range(0.0, 0.5) = 0.16;
uniform float facet_strength : hint_range(0.0, 1.0) = 0.88;
uniform float roughness_base : hint_range(0.1, 1.0) = 0.84;
uniform float metallic_base : hint_range(0.0, 1.0) = 0.0;
uniform float emission_strength : hint_range(0.0, 5.0) = 0.0;
uniform vec3 emission_color : source_color = vec3(1.0, 0.78, 0.34);
uniform bool is_roof = false;

varying vec3 v_world_pos;
varying float v_local_y;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.5);
	return fract(p.x * p.y);
}

float noise2(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

void vertex() {
	v_local_y = VERTEX.y;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Stylized low-poly geometric facet shading matching terrain & foliage!
	vec3 flat_n = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	if (dot(flat_n, NORMAL) < 0.0) {
		flat_n = -flat_n;
	}
	NORMAL = normalize(mix(NORMAL, flat_n, facet_strength));

	vec3 wn = normalize((INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz);
	// Triplanar-friendly mottling so vertical walls, curved arches & roofs never stretch!
	float n1 = noise2(v_world_pos.xz * tex_scale + v_world_pos.y * 0.28);
	float n2 = noise2(vec2(v_world_pos.x + v_world_pos.z, v_world_pos.y) * (tex_scale * 2.2));
	float mottle = mix(n1, n2, 0.42);

	vec3 col = mix(base_color, accent_color, smoothstep(0.28, 0.78, mottle) * pattern_strength * 2.5);

	// Subtle horizontal masonry coursing on walls OR overlapping shingle ripples on roofs!
	if (is_roof) {
		float shingle = sin(v_world_pos.y * 14.0 + n2 * 1.4) * 0.5 + 0.5;
		col *= mix(0.86, 1.08, smoothstep(0.2, 0.8, shingle));
	} else {
		float course = sin(v_world_pos.y * 3.8 + n1 * 0.9) * 0.5 + 0.5;
		col *= mix(0.92, 1.04, smoothstep(0.12, 0.35, course));
	}

	// Grounded painterly cool underside / warm top-edge separation
	float up = clamp(wn.y * 0.5 + 0.5, 0.0, 1.0);
	col = mix(col * shadow_tint * 0.90, col * 1.08, smoothstep(0.18, 0.85, up));

	ALBEDO = col;
	ROUGHNESS = clamp(roughness_base + (mottle - 0.5) * 0.10, 0.15, 0.98);
	METALLIC = metallic_base;
	SPECULAR = is_roof ? 0.28 : 0.18;
	if (emission_strength > 0.0) {
		EMISSION = emission_color * emission_strength;
	}
}
