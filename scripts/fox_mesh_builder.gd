extends RefCounted

# Builds smooth, continuous lofted fox anatomy meshes with zero sphere-sphere seams.
# Vertex color encodes smooth painted fur masks:
#   r = primary coat weight, g = cream/fluff marking weight, b = dark sock/tip weight.

static func _add_lofted_tube(
	st: SurfaceTool,
	rings: Array,
	radial_segments: int,
	cap_start: bool = true,
	cap_end: bool = true
) -> void:
	var ring_count := rings.size()
	if ring_count < 2:
		return

	var vert_grid: Array = []
	var col_grid: Array = []

	for r_i in range(ring_count):
		var ring: Dictionary = rings[r_i]
		var center: Vector3 = ring["pos"]
		var rx: float = ring["rx"]
		var ry: float = ring["ry"]
		var up_vec: Vector3 = ring.get("up", Vector3.UP).normalized()
		var right_vec: Vector3 = ring.get("right", Vector3.RIGHT).normalized()
		var base_col: Color = ring.get("col", Color(1.0, 0.0, 0.0, 1.0))
		var belly_fluff: float = ring.get("belly_fluff", 0.0)
		var cheek_fluff: float = ring.get("cheek_fluff", 0.0)
		var ridge_boost: float = ring.get("ridge_boost", 0.0)

		var row_v: Array[Vector3] = []
		var row_c: Array[Color] = []
		for s in range(radial_segments):
			var ang := (TAU / float(radial_segments)) * float(s)
			var cx := cos(ang)
			var sy := sin(ang)
			# Subtle organic ridge along spine / cheeks without separate intersecting geometry.
			var rx_mod := rx
			var ry_mod := ry
			if sy > 0.35 and ridge_boost > 0.0:
				ry_mod *= 1.0 + ridge_boost * pow((sy - 0.35) / 0.65, 2.0)
			if absf(cx) > 0.4 and cheek_fluff > 0.0:
				rx_mod *= 1.0 + cheek_fluff * pow((absf(cx) - 0.4) / 0.6, 1.4)

			var p := center + right_vec * (cx * rx_mod) + up_vec * (sy * ry_mod)
			row_v.append(p)

			# Blend cream fluff smoothly on underside / chest / cheeks.
			var fluff_w := base_col.g
			if belly_fluff > 0.0:
				var under_mask := clampf((-sy - 0.02) / 0.52, 0.0, 1.0)
				fluff_w = maxf(fluff_w, under_mask * belly_fluff)
			if cheek_fluff > 0.0:
				var side_mask := clampf((absf(cx) - 0.30) / 0.55, 0.0, 1.0) * clampf((0.45 - sy) / 0.85, 0.0, 1.0)
				fluff_w = maxf(fluff_w, side_mask * cheek_fluff)
			var dark_w := base_col.b
			var prim_w := maxf(0.0, 1.0 - fluff_w - dark_w)
			row_c.append(Color(prim_w, fluff_w, dark_w, 1.0))
		vert_grid.append(row_v)
		col_grid.append(row_c)

	# Detect whether tube travels along +(right x up) or -(right x up) so normals always point outward.
	var r0_tmp: Dictionary = rings[0]
	var r1_tmp: Dictionary = rings[1]
	var ref_right: Vector3 = r0_tmp.get("right", Vector3.RIGHT).normalized()
	var ref_up: Vector3 = r0_tmp.get("up", Vector3.UP).normalized()
	var tangent: Vector3 = (r1_tmp["pos"] as Vector3) - (r0_tmp["pos"] as Vector3)
	var flip_winding := ref_right.cross(ref_up).dot(tangent) < 0.0

	# Side quads (CW outward winding in Godot).
	for r_i in range(ring_count - 1):
		var v0_row: Array = vert_grid[r_i]
		var v1_row: Array = vert_grid[r_i + 1]
		var c0_row: Array = col_grid[r_i]
		var c1_row: Array = col_grid[r_i + 1]
		var tv0 := float(r_i) / float(ring_count - 1)
		var tv1 := float(r_i + 1) / float(ring_count - 1)
		for s in range(radial_segments):
			var sn := (s + 1) % radial_segments
			var tu0 := float(s) / float(radial_segments)
			var tu1 := float(s + 1) / float(radial_segments)

			var a: Vector3 = v0_row[s]
			var b: Vector3 = v0_row[sn]
			var c: Vector3 = v1_row[sn]
			var d: Vector3 = v1_row[s]

			var ca: Color = c0_row[s]
			var cb: Color = c0_row[sn]
			var cc: Color = c1_row[sn]
			var cd: Color = c1_row[s]

			if flip_winding:
				st.set_color(ca); st.set_uv(Vector2(tu0, tv0)); st.add_vertex(a)
				st.set_color(cb); st.set_uv(Vector2(tu1, tv0)); st.add_vertex(b)
				st.set_color(cc); st.set_uv(Vector2(tu1, tv1)); st.add_vertex(c)

				st.set_color(ca); st.set_uv(Vector2(tu0, tv0)); st.add_vertex(a)
				st.set_color(cc); st.set_uv(Vector2(tu1, tv1)); st.add_vertex(c)
				st.set_color(cd); st.set_uv(Vector2(tu0, tv1)); st.add_vertex(d)
			else:
				st.set_color(ca); st.set_uv(Vector2(tu0, tv0)); st.add_vertex(a)
				st.set_color(cc); st.set_uv(Vector2(tu1, tv1)); st.add_vertex(c)
				st.set_color(cb); st.set_uv(Vector2(tu1, tv0)); st.add_vertex(b)

				st.set_color(ca); st.set_uv(Vector2(tu0, tv0)); st.add_vertex(a)
				st.set_color(cd); st.set_uv(Vector2(tu0, tv1)); st.add_vertex(d)
				st.set_color(cc); st.set_uv(Vector2(tu1, tv1)); st.add_vertex(c)

	if cap_start:
		var r0: Dictionary = rings[0]
		var center0: Vector3 = r0["pos"]
		var col0: Color = r0.get("col", Color(1, 0, 0, 1))
		var v0_row: Array = vert_grid[0]
		var c0_row: Array = col_grid[0]
		for s in range(radial_segments):
			var sn := (s + 1) % radial_segments
			if flip_winding:
				st.set_color(col0); st.add_vertex(center0)
				st.set_color(c0_row[sn]); st.add_vertex(v0_row[sn])
				st.set_color(c0_row[s]); st.add_vertex(v0_row[s])
			else:
				st.set_color(col0); st.add_vertex(center0)
				st.set_color(c0_row[s]); st.add_vertex(v0_row[s])
				st.set_color(c0_row[sn]); st.add_vertex(v0_row[sn])

	if cap_end:
		var re: Dictionary = rings[ring_count - 1]
		var center_e: Vector3 = re["pos"]
		var col_e: Color = re.get("col", Color(1, 0, 0, 1))
		var ve_row: Array = vert_grid[ring_count - 1]
		var ce_row: Array = col_grid[ring_count - 1]
		for s in range(radial_segments):
			var sn := (s + 1) % radial_segments
			if flip_winding:
				st.set_color(col_e); st.add_vertex(center_e)
				st.set_color(ce_row[s]); st.add_vertex(ve_row[s])
				st.set_color(ce_row[sn]); st.add_vertex(ve_row[sn])
			else:
				st.set_color(col_e); st.add_vertex(center_e)
				st.set_color(ce_row[sn]); st.add_vertex(ve_row[sn])
				st.set_color(ce_row[s]); st.add_vertex(ve_row[s])


static func build_body_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)

	# Continuous sculpted fox body from rump (+Z) -> waist -> ribcage -> plush chest ruff -> neck (-Z).
	var rings := [
		{"pos": Vector3(0.0, 0.08, 0.56),  "rx": 0.06, "ry": 0.06, "col": Color(1,0,0,1), "belly_fluff": 0.0},
		{"pos": Vector3(0.0, 0.09, 0.48),  "rx": 0.25, "ry": 0.24, "col": Color(1,0,0,1), "belly_fluff": 0.15, "ridge_boost": 0.04},
		{"pos": Vector3(0.0, 0.08, 0.34),  "rx": 0.35, "ry": 0.33, "col": Color(1,0,0,1), "belly_fluff": 0.55, "ridge_boost": 0.05},
		{"pos": Vector3(0.0, 0.05, 0.16),  "rx": 0.34, "ry": 0.31, "col": Color(1,0,0,1), "belly_fluff": 0.85, "ridge_boost": 0.05},
		{"pos": Vector3(0.0, 0.05, -0.02), "rx": 0.36, "ry": 0.33, "col": Color(1,0,0,1), "belly_fluff": 0.92, "ridge_boost": 0.06},
		{"pos": Vector3(0.0, 0.08, -0.20), "rx": 0.42, "ry": 0.38, "col": Color(1,0,0,1), "belly_fluff": 1.0, "cheek_fluff": 0.10, "ridge_boost": 0.08},
		{"pos": Vector3(0.0, 0.10, -0.34), "rx": 0.44, "ry": 0.40, "col": Color(0.55,0.45,0,1), "belly_fluff": 1.0, "cheek_fluff": 0.16, "ridge_boost": 0.06},
		{"pos": Vector3(0.0, 0.18, -0.45), "rx": 0.32, "ry": 0.30, "col": Color(0.45,0.55,0,1), "belly_fluff": 1.0},
		{"pos": Vector3(0.0, 0.28, -0.48), "rx": 0.18, "ry": 0.18, "col": Color(0.85,0.15,0,1), "belly_fluff": 0.5},
		{"pos": Vector3(0.0, 0.32, -0.47), "rx": 0.05, "ry": 0.05, "col": Color(1,0,0,1)},
	]
	_add_lofted_tube(st, rings, 20, true, true)
	st.generate_normals()
	return st.commit()


static func build_head_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)

	# Continuous sculpted fox head from back cranium (+Z) -> plush wide cheeks -> tapered snout (-Z).
	var rings := [
		{"pos": Vector3(0.0, 0.10, 0.26),  "rx": 0.06, "ry": 0.05, "col": Color(1,0,0,1)},
		{"pos": Vector3(0.0, 0.11, 0.18),  "rx": 0.24, "ry": 0.22, "col": Color(1,0,0,1), "ridge_boost": 0.04},
		{"pos": Vector3(0.0, 0.10, 0.05),  "rx": 0.38, "ry": 0.30, "col": Color(1,0,0,1), "cheek_fluff": 0.38, "belly_fluff": 0.65, "ridge_boost": 0.08},
		{"pos": Vector3(0.0, 0.08, -0.08), "rx": 0.41, "ry": 0.28, "col": Color(1,0,0,1), "cheek_fluff": 0.58, "belly_fluff": 0.90, "ridge_boost": 0.06},
		{"pos": Vector3(0.0, 0.07, -0.20), "rx": 0.28, "ry": 0.22, "col": Color(1,0,0,1), "cheek_fluff": 0.32, "belly_fluff": 0.95},
		{"pos": Vector3(0.0, 0.04, -0.32), "rx": 0.15, "ry": 0.125, "col": Color(1,0,0,1), "belly_fluff": 1.0},
		{"pos": Vector3(0.0, 0.035, -0.43), "rx": 0.105, "ry": 0.09, "col": Color(1,0,0,1), "belly_fluff": 1.0},
		{"pos": Vector3(0.0, 0.04, -0.50), "rx": 0.055, "ry": 0.05, "col": Color(0.85,0.15,0,1), "belly_fluff": 0.4},
	]
	_add_lofted_tube(st, rings, 22, true, true)
	st.generate_normals()
	return st.commit()


static func build_tail_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)

	# Continuous ultra-fluffy fox tail arching smoothly upward with painted cream flame tip!
	var rings := [
		{"pos": Vector3(0.0, 0.00, -0.05), "rx": 0.08, "ry": 0.08, "col": Color(1,0,0,1)},
		{"pos": Vector3(0.0, 0.02, 0.08),  "rx": 0.17, "ry": 0.16, "col": Color(1,0,0,1)},
		{"pos": Vector3(0.0, 0.07, 0.28),  "rx": 0.29, "ry": 0.26, "col": Color(1,0,0,1)},
		{"pos": Vector3(0.0, 0.16, 0.52),  "rx": 0.36, "ry": 0.32, "col": Color(1,0,0,1)},
		{"pos": Vector3(0.0, 0.24, 0.78),  "rx": 0.37, "ry": 0.33, "col": Color(0.9,0.1,0,1)},
		{"pos": Vector3(0.0, 0.30, 1.02),  "rx": 0.31, "ry": 0.28, "col": Color(0.25,0.75,0,1)},
		{"pos": Vector3(0.0, 0.35, 1.24),  "rx": 0.22, "ry": 0.20, "col": Color(0,1,0,1)},
		{"pos": Vector3(0.0, 0.39, 1.44),  "rx": 0.11, "ry": 0.10, "col": Color(0,1,0,1)},
		{"pos": Vector3(0.0, 0.41, 1.56),  "rx": 0.025, "ry": 0.025, "col": Color(0,1,0,1)},
	]
	_add_lofted_tube(st, rings, 18, true, true)
	st.generate_normals()
	return st.commit()


static func build_leg_mesh(is_back_leg: bool) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)

	# Vertical loft from upper thigh/shoulder down into smooth dark sock and rounded paw!
	var thigh := 0.145 if is_back_leg else 0.112
	var thigh_z := 0.16 if is_back_leg else 0.115
	var rings := [
		{"pos": Vector3(0.0, 0.06, 0.0),    "rx": 0.05, "ry": 0.05, "right": Vector3.RIGHT, "up": Vector3.BACK, "col": Color(1,0,0,1)},
		{"pos": Vector3(0.0, 0.00, 0.01),   "rx": thigh, "ry": thigh_z, "right": Vector3.RIGHT, "up": Vector3.BACK, "col": Color(1,0,0,1)},
		{"pos": Vector3(0.0, -0.10, 0.01),  "rx": 0.105, "ry": 0.11, "right": Vector3.RIGHT, "up": Vector3.BACK, "col": Color(1,0,0,1)},
		{"pos": Vector3(0.0, -0.18, 0.00),  "rx": 0.088, "ry": 0.088, "right": Vector3.RIGHT, "up": Vector3.BACK, "col": Color(0.55,0,0.45,1)},
		{"pos": Vector3(0.0, -0.26, -0.01), "rx": 0.082, "ry": 0.082, "right": Vector3.RIGHT, "up": Vector3.BACK, "col": Color(0,0,1,1)},
		{"pos": Vector3(0.0, -0.34, -0.03), "rx": 0.088, "ry": 0.115, "right": Vector3.RIGHT, "up": Vector3.BACK, "col": Color(0,0,1,1)},
		{"pos": Vector3(0.0, -0.40, -0.035), "rx": 0.095, "ry": 0.125, "right": Vector3.RIGHT, "up": Vector3.BACK, "col": Color(0,0,1,1)},
		{"pos": Vector3(0.0, -0.43, -0.035), "rx": 0.04, "ry": 0.055, "right": Vector3.RIGHT, "up": Vector3.BACK, "col": Color(0,0,1,1)},
	]
	_add_lofted_tube(st, rings, 14, true, true)
	st.generate_normals()
	return st.commit()
