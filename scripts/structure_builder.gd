extends RefCounted

# Procedural non-blocky stylized low-poly architectural mesh builders for Project Blossom.
# Every triangle is checked independently against its outward normal for Godot 4 CW front-face winding.


static func _emit_tri(st: SurfaceTool, v0: Vector3, v1: Vector3, v2: Vector3, n0: Vector3, n1: Vector3, n2: Vector3, outward_hint: Vector3) -> void:
	if (v2 - v0).cross(v1 - v0).dot(outward_hint) >= 0.0:
		st.set_normal(n0); st.add_vertex(v0)
		st.set_normal(n1); st.add_vertex(v1)
		st.set_normal(n2); st.add_vertex(v2)
	else:
		st.set_normal(n0); st.add_vertex(v0)
		st.set_normal(n2); st.add_vertex(v2)
		st.set_normal(n1); st.add_vertex(v1)


static func _emit_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, outward_hint: Vector3) -> void:
	var n := (c - a).cross(b - a)
	if n.length_squared() < 0.000001:
		return
	if n.dot(outward_hint) < 0.0:
		n = -n
	n = n.normalized()
	_emit_tri(st, a, b, c, n, n, n, outward_hint)
	_emit_tri(st, a, c, d, n, n, n, outward_hint)


static func _add_loft_rings(st: SurfaceTool, rings: Array, centers: Array[Vector3], cap_bottom: bool, cap_top: bool) -> void:
	var ring_count := rings.size()
	if ring_count < 2:
		return
	var segs: int = (rings[0] as Array).size()
	for r in range(ring_count - 1):
		var r0: Array = rings[r]
		var r1: Array = rings[r + 1]
		var mid := (centers[r] + centers[r + 1]) * 0.5
		for k in range(segs):
			var kn := (k + 1) % segs
			var a: Vector3 = r0[k]
			var b: Vector3 = r0[kn]
			var c: Vector3 = r1[kn]
			var d: Vector3 = r1[k]
			var quad_c := (a + b + c + d) * 0.25
			var hint := quad_c - mid
			if hint.length_squared() < 0.00001:
				hint = Vector3.UP
			_emit_quad(st, a, b, c, d, hint)

	if cap_bottom:
		var r_bot: Array = rings[0]
		var c_bot: Vector3 = centers[0]
		for k in range(segs):
			var kn := (k + 1) % segs
			_emit_tri(st, c_bot, r_bot[k], r_bot[kn], Vector3.DOWN, Vector3.DOWN, Vector3.DOWN, Vector3.DOWN)

	if cap_top:
		var r_top: Array = rings[ring_count - 1]
		var c_top: Vector3 = centers[ring_count - 1]
		for k in range(segs):
			var kn := (k + 1) % segs
			_emit_tri(st, c_top, r_top[kn], r_top[k], Vector3.UP, Vector3.UP, Vector3.UP, Vector3.UP)


static func build_tapered_cylinder(bottom_r: float, top_r: float, height: float, sides: int, angle_offset: float = 0.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	var centers: Array[Vector3] = [Vector3.ZERO, Vector3(0.0, height, 0.0)]
	var r0: Array = []
	var r1: Array = []
	for k in range(sides):
		var a := (TAU / float(sides)) * float(k) + angle_offset
		r0.append(Vector3(cos(a) * bottom_r, 0.0, sin(a) * bottom_r))
		r1.append(Vector3(cos(a) * top_r, height, sin(a) * top_r))
	rings.append(r0)
	rings.append(r1)
	_add_loft_rings(st, rings, centers, true, top_r > 0.01)
	return st.commit()


static func build_flared_roof(bottom_r: float, top_r: float, height: float, sides: int, curve_power: float = 1.65, eave_drop: float = 0.22, angle_offset: float = 0.0) -> ArrayMesh:
	# Sweeping concave pagoda / fairy-tale castle spire roof (never a flat cone or box!).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var steps := 5
	var rings: Array = []
	var centers: Array[Vector3] = []
	for i in range(steps + 1):
		var t := float(i) / float(steps)
		var r := lerpf(top_r, bottom_r, pow(1.0 - t, curve_power))
		var y := t * height
		if i == 0:
			y -= eave_drop
		centers.append(Vector3(0.0, y, 0.0))
		var ring: Array = []
		for k in range(sides):
			var a := (TAU / float(sides)) * float(k) + angle_offset
			# Subtle corner upturn at the eaves for stylized medieval/fantasy flair
			var eave_lift := (1.0 - t) * (1.0 - t) * eave_drop * 0.45 * absf(cos(a * float(sides) * 0.5))
			ring.append(Vector3(cos(a) * r, y + eave_lift, sin(a) * r))
		rings.append(ring)
	_add_loft_rings(st, rings, centers, true, top_r > 0.01)
	return st.commit()


static func build_pitched_gable_roof(width: float, depth: float, height: float, overhang: float = 0.55) -> ArrayMesh:
	# Authentic concave medieval cottage roof sloping smoothly to both sides along X with triangular gables!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := width * 0.5 + overhang
	var hd := depth * 0.5 + overhang
	var ridge_hd := depth * 0.5 + overhang * 1.18
	var mid_h := height * 0.46

	# Front (+Z) & Back (-Z) roof slopes built from 2 curved panels each (slight medieval swoop)
	var fl_eave := Vector3(-hw, -0.18, hd)
	var fr_eave := Vector3(hw, -0.18, hd)
	var fl_mid := Vector3(-hw * 0.52, mid_h, hd * 0.99)
	var fr_mid := Vector3(hw * 0.52, mid_h, hd * 0.99)
	var f_ridge := Vector3(0.0, height, ridge_hd)

	var bl_eave := Vector3(-hw, -0.18, -hd)
	var br_eave := Vector3(hw, -0.18, -hd)
	var bl_mid := Vector3(-hw * 0.52, mid_h, -hd * 0.99)
	var br_mid := Vector3(hw * 0.52, mid_h, -hd * 0.99)
	var b_ridge := Vector3(0.0, height, -ridge_hd)

	# Left slope (-X)
	_emit_quad(st, bl_eave, fl_eave, fl_mid, bl_mid, Vector3(-1.0, 0.7, 0.0))
	_emit_quad(st, bl_mid, fl_mid, f_ridge, b_ridge, Vector3(-1.0, 0.7, 0.0))
	# Right slope (+X)
	_emit_quad(st, fr_eave, br_eave, br_mid, fr_mid, Vector3(1.0, 0.7, 0.0))
	_emit_quad(st, fr_mid, br_mid, b_ridge, f_ridge, Vector3(1.0, 0.7, 0.0))
	# Underside soffit (facing down so looking up under the eaves is solid!)
	_emit_quad(st, fl_eave, bl_eave, bl_mid, fl_mid, Vector3(0.0, -1.0, 0.0))
	_emit_quad(st, br_eave, fr_eave, fr_mid, br_mid, Vector3(0.0, -1.0, 0.0))
	# Front & back gable caps
	_emit_tri(st, fl_eave, fr_eave, fl_mid, Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK)
	_emit_tri(st, fr_eave, fr_mid, fl_mid, Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK)
	_emit_tri(st, fl_mid, fr_mid, f_ridge, Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK)

	_emit_tri(st, br_eave, bl_eave, br_mid, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD)
	_emit_tri(st, bl_eave, bl_mid, br_mid, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD)
	_emit_tri(st, br_mid, bl_mid, b_ridge, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD)

	return st.commit()


static func build_curved_arch(span: float, pillar_h: float, arch_rise: float, thickness: float, depth: float, segs: int = 10) -> ArrayMesh:
	# Sculpted continuous Romanesque/Gothic stone archway spanning along X with thickness along Z.
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var inner_r := span * 0.5
	var outer_r := inner_r + thickness
	var hz := depth * 0.5

	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var a0 := t0 * PI
		var a1 := t1 * PI
		# Slightly pointed gothic apex lift
		var apex0 := sin(a0) * sin(a0) * arch_rise * 0.16
		var apex1 := sin(a1) * sin(a1) * arch_rise * 0.16

		var in0 := Vector3(cos(a0) * inner_r, pillar_h + sin(a0) * arch_rise + apex0, 0.0)
		var in1 := Vector3(cos(a1) * inner_r, pillar_h + sin(a1) * arch_rise + apex1, 0.0)
		var out0 := Vector3(cos(a0) * outer_r, pillar_h + sin(a0) * (arch_rise + thickness * 0.92) + apex0, 0.0)
		var out1 := Vector3(cos(a1) * outer_r, pillar_h + sin(a1) * (arch_rise + thickness * 0.92) + apex1, 0.0)

		var f_in0 := in0 + Vector3(0.0, 0.0, hz)
		var f_in1 := in1 + Vector3(0.0, 0.0, hz)
		var f_out0 := out0 + Vector3(0.0, 0.0, hz)
		var f_out1 := out1 + Vector3(0.0, 0.0, hz)

		var b_in0 := in0 - Vector3(0.0, 0.0, hz)
		var b_in1 := in1 - Vector3(0.0, 0.0, hz)
		var b_out0 := out0 - Vector3(0.0, 0.0, hz)
		var b_out1 := out1 - Vector3(0.0, 0.0, hz)

		var mid_dir := (out0 + out1 - in0 - in1).normalized()
		# Front (+Z), Back (-Z), Outer rim, Inner soffit
		_emit_quad(st, f_in0, f_in1, f_out1, f_out0, Vector3.BACK)
		_emit_quad(st, b_in1, b_in0, b_out0, b_out1, Vector3.FORWARD)
		_emit_quad(st, f_out0, f_out1, b_out1, b_out0, mid_dir)
		_emit_quad(st, f_in1, f_in0, b_in0, b_in1, -mid_dir)
		if i == 0:
			_emit_quad(st, f_in0, f_out0, b_out0, b_in0, Vector3.DOWN)
		if i == segs - 1:
			_emit_quad(st, f_out1, f_in1, b_in1, b_out1, Vector3.DOWN)

	return st.commit()


static func build_torii_lintel(width: float, height: float, depth: float, curl_up: float = 0.72, segs: int = 10) -> ArrayMesh:
	# Sweeping gracefully upturned curved Torii kasagi lintel beam!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := width * 0.5
	var hh := height * 0.5
	var hd := depth * 0.5
	for i in range(segs):
		var u0 := lerpf(-1.0, 1.0, float(i) / float(segs))
		var u1 := lerpf(-1.0, 1.0, float(i + 1) / float(segs))
		var y0 := u0 * u0 * curl_up
		var y1 := u1 * u1 * curl_up
		var w_flare0 := 1.0 + 0.25 * u0 * u0
		var w_flare1 := 1.0 + 0.25 * u1 * u1

		var p00 := Vector3(u0 * hw, y0 - hh, hd * w_flare0)
		var p01 := Vector3(u0 * hw, y0 + hh, hd * w_flare0 * 1.12)
		var p02 := Vector3(u0 * hw, y0 + hh, -hd * w_flare0 * 1.12)
		var p03 := Vector3(u0 * hw, y0 - hh, -hd * w_flare0)

		var p10 := Vector3(u1 * hw, y1 - hh, hd * w_flare1)
		var p11 := Vector3(u1 * hw, y1 + hh, hd * w_flare1 * 1.12)
		var p12 := Vector3(u1 * hw, y1 + hh, -hd * w_flare1 * 1.12)
		var p13 := Vector3(u1 * hw, y1 - hh, -hd * w_flare1)

		_emit_quad(st, p00, p10, p11, p01, Vector3.BACK)
		_emit_quad(st, p13, p03, p02, p12, Vector3.FORWARD)
		_emit_quad(st, p01, p11, p12, p02, Vector3.UP)
		_emit_quad(st, p03, p13, p10, p00, Vector3.DOWN)
		if i == 0:
			_emit_quad(st, p03, p00, p01, p02, Vector3.LEFT)
		if i == segs - 1:
			_emit_quad(st, p10, p13, p12, p11, Vector3.RIGHT)
	return st.commit()


static func build_rounded_headstone(width: float, height: float, depth: float, arch_segs: int = 7) -> ArrayMesh:
	# Sculpted rounded/pointed gothic tombstone (replaces boxy slabs!).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := width * 0.5
	var hd := depth * 0.5
	var body_h := height * 0.68
	var rise := height * 0.32

	# Lower slightly tapered slab
	var bw := hw * 1.08
	var tw := hw * 0.96
	_emit_quad(st, Vector3(-bw, 0.0, hd), Vector3(bw, 0.0, hd), Vector3(tw, body_h, hd), Vector3(-tw, body_h, hd), Vector3.BACK)
	_emit_quad(st, Vector3(bw, 0.0, -hd), Vector3(-bw, 0.0, -hd), Vector3(-tw, body_h, -hd), Vector3(tw, body_h, -hd), Vector3.FORWARD)
	_emit_quad(st, Vector3(-bw, 0.0, -hd), Vector3(-bw, 0.0, hd), Vector3(-tw, body_h, hd), Vector3(-tw, body_h, -hd), Vector3.LEFT)
	_emit_quad(st, Vector3(bw, 0.0, hd), Vector3(bw, 0.0, -hd), Vector3(tw, body_h, -hd), Vector3(tw, body_h, hd), Vector3.RIGHT)

	# Arched sculpted crown
	var f_center := Vector3(0.0, body_h, hd)
	var b_center := Vector3(0.0, body_h, -hd)
	for i in range(arch_segs):
		var a0 := (float(i) / float(arch_segs)) * PI
		var a1 := (float(i + 1) / float(arch_segs)) * PI
		var apex0 := sin(a0) * sin(a0) * rise * 0.25
		var apex1 := sin(a1) * sin(a1) * rise * 0.25
		var p0 := Vector3(cos(a0) * tw, body_h + sin(a0) * rise + apex0, 0.0)
		var p1 := Vector3(cos(a1) * tw, body_h + sin(a1) * rise + apex1, 0.0)
		_emit_tri(st, f_center, p0 + Vector3(0, 0, hd), p1 + Vector3(0, 0, hd), Vector3.BACK, Vector3.BACK, Vector3.BACK, Vector3.BACK)
		_emit_tri(st, b_center, p1 - Vector3(0, 0, hd), p0 - Vector3(0, 0, hd), Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD, Vector3.FORWARD)
		var rim_hint := ((p0 + p1) * 0.5 - Vector3(0.0, body_h, 0.0)).normalized()
		_emit_quad(st, p0 + Vector3(0, 0, hd), p1 + Vector3(0, 0, hd), p1 - Vector3(0, 0, hd), p0 - Vector3(0, 0, hd), rim_hint)
	return st.commit()


static func build_obelisk(bottom_r: float, top_r: float, shaft_h: float, cap_h: float, sides: int = 8) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	var centers: Array[Vector3] = [Vector3.ZERO, Vector3(0.0, shaft_h, 0.0), Vector3(0.0, shaft_h + cap_h, 0.0)]
	var r0: Array = []
	var r1: Array = []
	var r2: Array = []
	for k in range(sides):
		var a := (TAU / float(sides)) * float(k) + PI / float(sides)
		r0.append(Vector3(cos(a) * bottom_r, 0.0, sin(a) * bottom_r))
		r1.append(Vector3(cos(a) * top_r, shaft_h, sin(a) * top_r))
		r2.append(Vector3(0.0, shaft_h + cap_h, 0.0))
	rings.append(r0)
	rings.append(r1)
	rings.append(r2)
	_add_loft_rings(st, rings, centers, true, false)
	return st.commit()


static func build_banner(width: float, length: float) -> ArrayMesh:
	# Gentle rippling medieval swallow-tail banner waving along +X!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 5
	for i in range(segs):
		var t0 := float(i) / float(segs)
		var t1 := float(i + 1) / float(segs)
		var x0 := t0 * length
		var x1 := t1 * length
		var w0 := width * (1.0 - t0 * 0.25)
		var w1 := width * (1.0 - t1 * 0.25)
		var z0 := sin(t0 * 4.5) * 0.14 * t0
		var z1 := sin(t1 * 4.5) * 0.14 * t1
		var p00 := Vector3(x0, -w0 * 0.5, z0)
		var p01 := Vector3(x0, w0 * 0.5, z0)
		var p10 := Vector3(x1, -w1 * 0.5, z1)
		var p11 := Vector3(x1, w1 * 0.5, z1)
		_emit_quad(st, p00, p10, p11, p01, Vector3.BACK)
		_emit_quad(st, p10, p00, p01, p11, Vector3.FORWARD)
	return st.commit()


static func build_chamfered_box(size: Vector3, bevel: float = 0.18) -> ArrayMesh:
	# Sculpted beveled plinth / stone slab catching crisp stylized low-poly edge highlights!
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hx := size.x * 0.5
	var hy := size.y * 0.5
	var hz := size.z * 0.5
	var b := minf(bevel, minf(hx, minf(hy, hz)) * 0.4)
	var bx := hx - b
	var bz := hz - b
	var ix := maxf(hx - b, hx * 0.1)
	var iz := maxf(hz - b, hz * 0.1)
	var tx := maxf(bx - b * 0.35, hx * 0.1)
	var tz := maxf(bz - b * 0.35, hz * 0.1)
	var r0: Array = [Vector3(-hx, -hy, -bz), Vector3(-bx, -hy, -hz), Vector3(bx, -hy, -hz), Vector3(hx, -hy, -bz), Vector3(hx, -hy, bz), Vector3(bx, -hy, hz), Vector3(-bx, -hy, hz), Vector3(-hx, -hy, bz)]
	var r1: Array = [Vector3(-hx, hy - b, -bz), Vector3(-bx, hy - b, -hz), Vector3(bx, hy - b, -hz), Vector3(hx, hy - b, -bz), Vector3(hx, hy - b, bz), Vector3(bx, hy - b, hz), Vector3(-bx, hy - b, hz), Vector3(-hx, hy - b, bz)]
	var r2: Array = [Vector3(-ix, hy, -tz), Vector3(-tx, hy, -iz), Vector3(tx, hy, -iz), Vector3(ix, hy, -tz), Vector3(ix, hy, tz), Vector3(tx, hy, iz), Vector3(-tx, hy, iz), Vector3(-ix, hy, tz)]
	_add_loft_rings(st, [r0, r1, r2], [Vector3(0, -hy, 0), Vector3(0, hy - b, 0), Vector3(0, hy, 0)], true, true)
	return st.commit()
