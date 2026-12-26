shader_type spatial;

uniform vec3 grass_color_a : source_color = vec3(0.20, 0.38, 0.14);
uniform vec3 grass_color_b : source_color = vec3(0.30, 0.47, 0.18);
uniform vec3 dirt_color : source_color = vec3(0.38, 0.28, 0.19);
uniform vec3 path_color : source_color = vec3(0.46, 0.32, 0.19);
uniform vec3 path_edge_color : source_color = vec3(0.33, 0.23, 0.14);
uniform vec3 rock_color_a : source_color = vec3(0.36, 0.35, 0.36);
uniform vec3 rock_color_b : source_color = vec3(0.49, 0.46, 0.44);
uniform vec3 snow_color : source_color = vec3(0.95, 0.97, 1.0);
uniform float slope_dirt_start : hint_range(0.0, 1.0) = 0.87;
uniform float slope_rock_start : hint_range(0.0, 1.0) = 0.76;
uniform float snow_height_start : hint_range(0.0, 80.0) = 38.0;
uniform float snow_height_end : hint_range(0.0, 100.0) = 52.0;
uniform float color_noise_scale = 0.065;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, f.x), mix(c, d, f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * value_noise(p);
		p *= 2.03;
		amp *= 0.5;
	}
	return v;
}

float seg_dist(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 0.0001), 0.0, 1.0);
	return length(p - (a + ab * t));
}

float path_distance(vec2 p) {
	// Subtle organic winding curve matching terrain_generator.gd _path_distance()
	vec2 wp = p + vec2(sin(p.y * 0.045) * 4.2, cos(p.x * 0.045) * 4.2);
	float d = 9999.0;
	d = min(d, seg_dist(wp, vec2(0.0, 0.0), vec2(6.0, -8.0)));
	d = min(d, seg_dist(wp, vec2(6.0, -8.0), vec2(0.0, -82.0)));
	d = min(d, seg_dist(wp, vec2(0.0, 0.0), vec2(95.0, -25.0)));
	d = min(d, seg_dist(wp, vec2(0.0, 0.0), vec2(-105.0, 45.0)));
	d = min(d, seg_dist(wp, vec2(0.0, 0.0), vec2(24.0, 56.0)));
	d = min(d, seg_dist(wp, vec2(24.0, 56.0), vec2(58.0, 92.0)));
	d = min(d, seg_dist(wp, vec2(6.0, -8.0), vec2(-72.0, -75.0)));
	d = min(d, seg_dist(wp, vec2(95.0, -25.0), vec2(132.0, 85.0)));
	return d;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	float n = fbm(v_world_pos.xz * color_noise_scale);
	float detail = value_noise(v_world_pos.xz * 0.55);

	// Horizontal strata tint for stylized cliff faces.
	float strata = sin(v_world_pos.y * 1.15 + n * 2.5) * 0.5 + 0.5;
	vec3 rock_col = mix(rock_color_a, rock_color_b, smoothstep(0.2, 0.8, strata * 0.65 + detail * 0.35));

	vec3 ground_grass = mix(grass_color_a, grass_color_b, smoothstep(0.25, 0.75, n));
	ground_grass *= mix(0.90, 1.08, detail);

	float up = clamp(v_world_normal.y, 0.0, 1.0);
	float dirt_mask = 1.0 - smoothstep(slope_dirt_start - 0.07, slope_dirt_start, up + (n - 0.5) * 0.08);
	float rock_mask = 1.0 - smoothstep(slope_rock_start - 0.09, slope_rock_start, up + (detail - 0.5) * 0.07);

	vec3 albedo = mix(ground_grass, dirt_color * mix(0.88, 1.12, detail), dirt_mask);

	// Winding brown country dirt paths connecting landmarks & bonfires!
	float pd = path_distance(v_world_pos.xz);
	float path_mask = 1.0 - smoothstep(2.6, 4.1, pd + (detail - 0.5) * 0.85);
	float path_inner = 1.0 - smoothstep(0.4, 2.4, pd + (n - 0.5) * 0.65);
	vec3 path_col = mix(path_edge_color, path_color, path_inner) * mix(0.88, 1.12, detail);
	albedo = mix(albedo, path_col, path_mask * smoothstep(0.72, 0.86, up));

	albedo = mix(albedo, rock_col, rock_mask);

	// Snow caps on high peaks, sticking mostly to flatter ledges.
	float snow_height_mask = smoothstep(snow_height_start, snow_height_end, v_world_pos.y + (n - 0.5) * 3.5);
	float snow_slope_mask = smoothstep(0.55, 0.78, up + (detail - 0.5) * 0.08);
	float snow_mask = snow_height_mask * snow_slope_mask;
	albedo = mix(albedo, snow_color * mix(0.94, 1.02, detail), snow_mask);

	// Stylized low-poly geometric facet shading via screen-space derivatives (Blender-style flat facets).
	vec3 flat_n = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
	if (dot(flat_n, NORMAL) < 0.0) {
		flat_n = -flat_n;
	}
	NORMAL = normalize(mix(NORMAL, flat_n, 0.85));

	ALBEDO = albedo;
	ROUGHNESS = mix(mix(0.90, 0.78, rock_mask), 0.70, snow_mask);
	SPECULAR = mix(0.18, 0.30, snow_mask);
}
